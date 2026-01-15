"""
Полная админ-панель для управления казино-ботом
Все функции из ТЗ: управление играми, призами, запасами, пользователями, выводами, статистикой
"""

import logging
from datetime import datetime, timedelta
from aiogram import types, Router, F, Bot
from aiogram.filters import Command, or_f
from aiogram.fsm.context import FSMContext
from aiogram.fsm.state import State, StatesGroup
import psycopg2
from psycopg2.extras import RealDictCursor
import os
import re
import requests
from bs4 import BeautifulSoup
import json
import aiohttp
import gzip
from pathlib import Path
from PIL import Image
import io
import uuid

logger = logging.getLogger(__name__)

# ===== КОНФИГУРАЦИЯ =====
ADMIN_IDS = [7137240331, 7782266402]
logger.info(f"✅ Админы: {ADMIN_IDS}")

admin_router = Router()

# ===== ВСПОМОГАТЕЛЬНЫЕ ФУНКЦИИ =====

async def convert_tgs_to_gif(tgs_path: Path) -> Path:
    """
    Конвертирует .tgs (Telegram animated sticker) в .gif
    .tgs = gzip-архив с JSON (Lottie animation)
    """
    try:
        # Отключаем лишний лог от Pillow, чтобы не спамить в консоль
        logging.getLogger("PIL").setLevel(logging.INFO)
        
        import lottie
        from lottie.exporters.gif import export_gif
        from lottie.parsers.tgs import parse_tgs
        
        gif_path = tgs_path.with_suffix('.gif')
        static_path = tgs_path.with_suffix('.png') # Статичный кадр
        
        # Парсим .tgs
        animation = parse_tgs(str(tgs_path))
        
        # 1. Сохраняем статичный первый кадр (для игр)
        from lottie.exporters.cairo import export_png
        export_png(animation, str(static_path), frame=0)
        
        # 2. Сохраняем GIF (для выигрыша)
        logger.info(f"⏳ Начинаем конвертацию {tgs_path.name} ({animation.duration} кадров)...")
        export_gif(animation, str(gif_path))
        
        if gif_path.exists():
            logger.info(f"✅ Успешная конвертация .tgs -> .gif и .png: {gif_path}")
            return gif_path
        return None
        
    except Exception as e:
        logger.error(f"❌ Ошибка конвертации .tgs: {e}")
        return None

async def download_and_save_image(bot: Bot, file_id: str, is_tgs: bool = False) -> str:
    """
    Скачивает изображение с Telegram и сохраняет локально.
    Для .tgs файлов конвертирует в .gif и .png.
    Всегда возвращает локальный путь (/uploads/prizes/...)
    """
    try:
        # Создаём директорию если её нет
        upload_dir = Path('/app/uploads/prizes')
        upload_dir.mkdir(parents=True, exist_ok=True)
        
        # Получаем файл
        file = await bot.get_file(file_id)
        
        # Генерируем уникальное имя файла
        file_ext = Path(file.file_path).suffix or '.jpg'
        unique_filename = f"{uuid.uuid4().hex}{file_ext}"
        local_path = upload_dir / unique_filename
        
        # Скачиваем файл
        bot_token = os.getenv('TELEGRAM_BOT_TOKEN')
        file_url = f"https://api.telegram.org/file/bot{bot_token}/{file.file_path}"
        
        async with aiohttp.ClientSession() as session:
            async with session.get(file_url) as resp:
                if resp.status == 200:
                    file_data = await resp.read()
                    
                    # Всегда сначала сохраняем оригинал локально
                    with open(local_path, 'wb') as f:
                        f.write(file_data)
                    
                    # Если это .tgs, пытаемся конвертировать
                    if is_tgs:
                        # Пытаемся конвертировать в .gif (и .png внутри)
                        gif_path = await convert_tgs_to_gif(local_path)
                        
                        if gif_path and gif_path.exists():
                            # Если конвертация успешна, возвращаем путь к GIF
                            # Оригинальный .tgs удаляется внутри convert_tgs_to_gif или здесь
                            try: os.remove(local_path) 
                            except: pass
                            return f"/uploads/prizes/{gif_path.name}"
                        else:
                            logger.warning(f"⚠️ Конвертация .tgs не удалась, оставляем оригинал")
                            # Если не удалось - оставляем .tgs как есть
                    
                    # Возвращаем путь для фронтенда (относительно корня сервера)
                    return f"/uploads/prizes/{unique_filename}"
                else:
                    logger.error(f"❌ Ошибка Telegram API: {resp.status}")
                    return None
                    
    except Exception as e:
        logger.error(f"❌ Ошибка сохранения изображения: {e}")
        return None

def is_admin(user_id: int) -> bool:
    return user_id in ADMIN_IDS

def get_db():
    return psycopg2.connect(
        host=os.getenv('DB_HOST', 'postgres'),
        port=os.getenv('DB_PORT', '5432'),
        database=os.getenv('DB_NAME', 'rich_bot_db'),
        user=os.getenv('DB_USER', 'rich_bot_user'),
        password=os.getenv('DB_PASSWORD', 'changeme')
    )

def log_action(admin_id: int, action: str, target_type: str = None, target_id: int = None, details: dict = None):
    try:
        conn = get_db()
        cur = conn.cursor()
        cur.execute("""
            INSERT INTO admin_actions_log (admin_id, action_type, target_type, target_id, details)
            VALUES (%s, %s, %s, %s, %s)
        """, (admin_id, action, target_type, target_id, json.dumps(details) if details else None))
        conn.commit()
        conn.close()
    except: pass

def update_quantity(prize_type: str, prize_id: int, qty: int, admin_id: int, action: str, comment: str = None):
    try:
        conn = get_db()
        cur = conn.cursor()
        table = 'slot_prizes' if prize_type == 'slot' else ('roulette_prizes' if prize_type == 'roulette' else 'egg_prizes')
        cur.execute(f"SELECT quantity FROM {table} WHERE id = %s", (prize_id,))
        old = cur.fetchone()[0]
        cur.execute(f"UPDATE {table} SET quantity = %s WHERE id = %s", (qty, prize_id))
        cur.execute("""
            INSERT INTO prize_inventory_log (prize_type, prize_id, admin_id, action, old_quantity, new_quantity, change_amount, comment)
            VALUES (%s, %s, %s, %s, %s, %s, %s, %s)
        """, (prize_type, prize_id, admin_id, action, old, qty, qty - old, comment))
        conn.commit()
        conn.close()
        return True
    except:
        return False

def parse_fragment_nft(url: str) -> dict:
    """Простой парсинг только названия и цены (без изображений)"""
    try:
        response = requests.get(url, headers={'User-Agent': 'Mozilla/5.0'}, timeout=10)
        soup = BeautifulSoup(response.text, 'html.parser')
        
        title = soup.find('span', class_='tm-section-header-domain')
        name = title.get_text(strip=True) if title else "NFT"
        
        prices = []
        for div in soup.find_all('div', class_='table-cell-value'):
            match = re.search(r'([\d\s,]+)', div.get_text())
            if match:
                try: prices.append(float(match.group(1).replace(' ', '').replace(',', '')))
                except: pass
        
        return {'name': name, 'price_ton': min(prices) if prices else 0, 'error': None}
    except Exception as e:
        logging.error(f"Fragment parse error: {e}")
        return {'error': str(e)}

# ===== FSM STATES =====
class SlotStates(StatesGroup):
    cost = State()
    edit_field = State(); edit_value = State(); edit_id = State()

class RouletteStates(StatesGroup):
    name = State(); icon = State(); cost = State()
    category = State()
    edit_field = State(); edit_value = State(); edit_id = State()

class EggStates(StatesGroup):
    name = State(); icon = State(); cost = State()
    category = State()
    edit_field = State(); edit_value = State(); edit_id = State()

class PrizeStates(StatesGroup):
    type = State(); game_id = State(); name = State(); icon = State()
    value = State(); prob = State(); qty = State(); rarity = State(); stock = State(); alert = State(); image = State()
    edit_field = State(); edit_value = State(); edit_id = State(); edit_type = State()
    link = State(); link_price = State(); link_qty = State()

class InventoryStates(StatesGroup):
    prize_id = State(); prize_type = State(); action = State(); amount = State(); comment = State()

class UserStates(StatesGroup):
    user_id = State(); action = State(); value = State(); comment = State()

class WithdrawalStates(StatesGroup):
    id = State(); action = State(); comment = State()

# ===== ГЛАВНОЕ МЕНЮ =====
@admin_router.message(Command("cancel"))
async def cancel_action(msg: types.Message, state: FSMContext):
    """Глобальная отмена любого действия"""
    if not is_admin(msg.from_user.id): return
    
    current_state = await state.get_state()
    if current_state is None:
        await msg.answer("Нечего отменять")
        return
    
    await state.clear()
    await msg.answer("❌ Отменено. Используйте /admin для возврата в меню")

@admin_router.message(Command("admin"))
async def admin_menu(msg: types.Message, state: FSMContext):
    if not is_admin(msg.from_user.id):
        await msg.answer("❌ Нет прав")
        return
    
    # Очищаем любое активное состояние
    await state.clear()
    
    kb = types.InlineKeyboardMarkup(inline_keyboard=[
        [types.InlineKeyboardButton(text="🎰 Слоты", callback_data="admin_slots"),
         types.InlineKeyboardButton(text="🎡 Рулетки", callback_data="admin_roulettes")],
        [types.InlineKeyboardButton(text="🥚 Яйца", callback_data="admin_eggs"),
         types.InlineKeyboardButton(text="📦 Запасы", callback_data="admin_inventory")],
        [types.InlineKeyboardButton(text="👥 Пользователи", callback_data="admin_users"),
         types.InlineKeyboardButton(text="💳 Выводы", callback_data="admin_withdrawals")],
        [types.InlineKeyboardButton(text="📊 Статистика", callback_data="admin_stats")]
    ])
    await msg.answer("🎮 <b>АДМИН ПАНЕЛЬ</b>", reply_markup=kb, parse_mode="HTML")

# ===== СЛОТЫ =====
@admin_router.callback_query(F.data == "admin_slots")
async def slots_menu(cb: types.CallbackQuery):
    if not is_admin(cb.from_user.id): return
    
    conn = get_db(); cur = conn.cursor()
    cur.execute("SELECT COUNT(*) FROM slot_machines WHERE is_active = true")
    active = cur.fetchone()[0]
    cur.execute("SELECT COUNT(*) FROM slot_machines")
    total = cur.fetchone()[0]
    conn.close()
    
    kb = types.InlineKeyboardMarkup(inline_keyboard=[
        [types.InlineKeyboardButton(text="➕ Добавить", callback_data="slot_add"),
         types.InlineKeyboardButton(text="📋 Список", callback_data="slot_list")],
        [types.InlineKeyboardButton(text="🎁 Призы", callback_data="slot_prizes"),
         types.InlineKeyboardButton(text="◀️ Назад", callback_data="admin_back")]
    ])
    await cb.message.edit_text(f"🎰 <b>СЛОТЫ</b>\n\nАктивных: {active}\nВсего: {total}", reply_markup=kb, parse_mode="HTML")

@admin_router.callback_query(F.data == "slot_add")
async def slot_add_start(cb: types.CallbackQuery, state: FSMContext):
    if not is_admin(cb.from_user.id): return
    await cb.message.edit_text("Введите цену слота в звёздах:\n\n💡 /cancel - отмена")
    await state.set_state(SlotStates.cost)

@admin_router.message(SlotStates.cost)
async def slot_add_cost(msg: types.Message, state: FSMContext):
    try:
        cost = int(msg.text)
        
        # Генерируем название и иконку автоматически
        icon = "🎰"
        name = f"Слот за {cost}⭐"
        
        conn = get_db(); cur = conn.cursor()
        cur.execute("""
            INSERT INTO slot_machines (name, icon, cost, category, is_active)
            VALUES (%s, %s, %s, 'normis', true) RETURNING id
        """, (name, icon, cost))
        slot_id = cur.fetchone()[0]
        conn.commit(); conn.close()
        
        log_action(msg.from_user.id, 'create_slot', 'slot', slot_id, {'cost': cost, 'name': name})
        await msg.answer(f"✅ Слот создан!\n\n{icon} {name}\nID: {slot_id}")
        await state.clear()
    except ValueError:
        await msg.answer("❌ Введите число")
    except Exception as e:
        await msg.answer(f"❌ Ошибка: {e}")

@admin_router.callback_query(F.data == "slot_list")
async def slot_list(cb: types.CallbackQuery):
    if not is_admin(cb.from_user.id): return
    
    conn = get_db(); cur = conn.cursor(cursor_factory=RealDictCursor)
    cur.execute("""
        SELECT s.*, COUNT(sp.id) as prize_count 
        FROM slot_machines s
        LEFT JOIN slot_prizes sp ON sp.slot_machine_id = s.id
        GROUP BY s.id ORDER BY s.id DESC LIMIT 20
    """)
    slots = cur.fetchall(); conn.close()
    
    if not slots:
        await cb.answer("Нет слотов", show_alert=True)
        return
    
    text = "🎰 <b>СПИСОК СЛОТОВ</b>\n\n"
    kb = []
    for s in slots:
        status = "✅" if s['is_active'] else "❌"
        text += f"{status} {s['icon']} <b>{s['name']}</b> (⭐{s['cost']}) - Призов: {s['prize_count']}\n"
        kb.append([types.InlineKeyboardButton(text=f"{s['icon']} {s['name']}", callback_data=f"slot_view_{s['id']}")])
    
    kb.append([types.InlineKeyboardButton(text="◀️ Назад", callback_data="admin_slots")])
    await cb.message.edit_text(text, reply_markup=types.InlineKeyboardMarkup(inline_keyboard=kb), parse_mode="HTML")

@admin_router.callback_query(F.data.startswith("slot_view_"))
async def slot_view(cb: types.CallbackQuery):
    if not is_admin(cb.from_user.id): return
    
    slot_id = int(cb.data.split("_")[2])
    conn = get_db(); cur = conn.cursor(cursor_factory=RealDictCursor)
    cur.execute("SELECT * FROM slot_machines WHERE id = %s", (slot_id,))
    s = cur.fetchone()
    cur.execute("SELECT COUNT(*) FROM slot_prizes WHERE slot_machine_id = %s", (slot_id,))
    prize_count = cur.fetchone()['count']
    conn.close()
    
    text = f"🎰 <b>{s['name']}</b>\n\n"
    text += f"Иконка: {s['icon']}\n"
    text += f"Цена: ⭐ {s['cost']}\n"
    text += f"Призов: {prize_count}\n"
    text += f"Статус: {'✅ Активен' if s['is_active'] else '❌ Выключен'}\n"
    if s.get('image_url'):
        text += f"Изображение: {s['image_url'][:50]}...\n"
    
    kb = types.InlineKeyboardMarkup(inline_keyboard=[
        [types.InlineKeyboardButton(text="✏️ Редактировать", callback_data=f"slot_edit_{slot_id}"),
         types.InlineKeyboardButton(text="🎁 Призы", callback_data=f"slot_prizes_{slot_id}")],
        [types.InlineKeyboardButton(text="🔄 Вкл/Выкл", callback_data=f"slot_toggle_{slot_id}"),
         types.InlineKeyboardButton(text="🗑 Удалить", callback_data=f"slot_delete_{slot_id}")],
        [types.InlineKeyboardButton(text="◀️ Назад", callback_data="slot_list")]
    ])
    await cb.message.edit_text(text, reply_markup=kb, parse_mode="HTML")

@admin_router.callback_query(F.data.startswith("slot_edit_"))
async def slot_edit(cb: types.CallbackQuery, state: FSMContext):
    if not is_admin(cb.from_user.id): return
    
    slot_id = int(cb.data.split("_")[2])
    await state.update_data(edit_id=slot_id)
    
    kb = types.InlineKeyboardMarkup(inline_keyboard=[
        [types.InlineKeyboardButton(text="Название", callback_data="sloted_name"),
         types.InlineKeyboardButton(text="Иконка", callback_data="sloted_icon")],
        [types.InlineKeyboardButton(text="Цена", callback_data="sloted_cost"),
         types.InlineKeyboardButton(text="Изображение", callback_data="sloted_image")],
        [types.InlineKeyboardButton(text="◀️ Отмена", callback_data=f"slot_view_{slot_id}")]
    ])
    await cb.message.edit_text("Что редактируем?", reply_markup=kb)

@admin_router.callback_query(F.data.startswith("sloted_"))
async def slot_edit_field(cb: types.CallbackQuery, state: FSMContext):
    field = cb.data.split("_")[1]
    await state.update_data(edit_field=field)
    await state.set_state(SlotStates.edit_value)
    
    field_names = {'name': 'название', 'icon': 'иконку', 'cost': 'цену', 'image': 'URL изображения'}
    await cb.message.edit_text(f"Введите новое значение ({field_names.get(field, field)}):\n\n💡 /cancel - отмена")

@admin_router.callback_query(F.data.startswith("catset_"))
async def slot_edit_category_save(cb: types.CallbackQuery, state: FSMContext):
    category = cb.data.split("_")[1]
    data = await state.get_data()
    slot_id = data['edit_id']
    
    try:
        conn = get_db(); cur = conn.cursor()
        cur.execute("UPDATE slot_machines SET category = %s WHERE id = %s", (category, slot_id))
        conn.commit(); conn.close()
        
        log_action(cb.from_user.id, 'edit_slot', 'slot', slot_id, {'category': category})
        await cb.message.edit_text(f"✅ Категория обновлена на: {category}")
    except Exception as e:
        await cb.message.edit_text(f"❌ Ошибка: {e}")
    
    await state.clear()

@admin_router.message(SlotStates.edit_value)
async def slot_edit_save(msg: types.Message, state: FSMContext):
    data = await state.get_data()
    slot_id = data['edit_id']
    field = data['edit_field']
    value = msg.text
    
    field_map = {'name': 'name', 'icon': 'icon', 'cost': 'cost', 'image': 'image_url'}
    db_field = field_map.get(field)
    
    try:
        if field == 'cost':
            value = int(value)
        
        conn = get_db(); cur = conn.cursor()
        cur.execute(f"UPDATE slot_machines SET {db_field} = %s WHERE id = %s", (value, slot_id))
        conn.commit(); conn.close()
        
        log_action(msg.from_user.id, 'edit_slot', 'slot', slot_id, {field: value})
        await msg.answer(f"✅ Обновлено!")
    except Exception as e:
        await msg.answer(f"❌ Ошибка: {e}")
    
    await state.clear()

@admin_router.callback_query(F.data.startswith("slot_toggle_"))
async def slot_toggle(cb: types.CallbackQuery):
    if not is_admin(cb.from_user.id): return
    
    slot_id = int(cb.data.split("_")[2])
    conn = get_db(); cur = conn.cursor()
    cur.execute("UPDATE slot_machines SET is_active = NOT is_active WHERE id = %s RETURNING is_active", (slot_id,))
    new_status = cur.fetchone()[0]
    conn.commit(); conn.close()
    
    log_action(cb.from_user.id, 'toggle_slot', 'slot', slot_id, {'active': new_status})
    await cb.answer(f"{'✅ Включен' if new_status else '❌ Выключен'}")
    await slot_view(cb)

@admin_router.callback_query(F.data.startswith("slot_delete_"))
async def slot_delete_confirm(cb: types.CallbackQuery):
    if not is_admin(cb.from_user.id): return
    
    slot_id = int(cb.data.split("_")[2])
    kb = types.InlineKeyboardMarkup(inline_keyboard=[
        [types.InlineKeyboardButton(text="✅ Да, удалить", callback_data=f"slotdel_yes_{slot_id}"),
         types.InlineKeyboardButton(text="❌ Отмена", callback_data=f"slot_view_{slot_id}")]
    ])
    await cb.message.edit_text("⚠️ Удалить слот и все его призы?", reply_markup=kb)

@admin_router.callback_query(F.data.startswith("slotdel_yes_"))
async def slot_delete_yes(cb: types.CallbackQuery):
    if not is_admin(cb.from_user.id): return
    
    slot_id = int(cb.data.split("_")[2])
    conn = get_db(); cur = conn.cursor()
    cur.execute("DELETE FROM slot_prizes WHERE slot_machine_id = %s", (slot_id,))
    cur.execute("DELETE FROM slot_machines WHERE id = %s", (slot_id,))
    conn.commit(); conn.close()
    
    log_action(cb.from_user.id, 'delete_slot', 'slot', slot_id)
    await cb.answer("✅ Удалено")
    await slots_menu(cb)

# ===== ПРИЗЫ СЛОТОВ =====
@admin_router.callback_query(F.data == "slot_prizes")
async def slot_prizes_menu(cb: types.CallbackQuery):
    if not is_admin(cb.from_user.id): return
    
    conn = get_db(); cur = conn.cursor(cursor_factory=RealDictCursor)
    cur.execute("""
        SELECT sp.*, sm.name as slot_name
        FROM slot_prizes sp
        JOIN slot_machines sm ON sp.slot_machine_id = sm.id
        ORDER BY sp.id DESC LIMIT 20
    """)
    prizes = cur.fetchall(); conn.close()
    
    text = "🎁 <b>ПРИЗЫ СЛОТОВ</b>\n\n"
    kb = []
    
    for p in prizes:
        qty_text = f"({p['quantity']})" if p['quantity'] >= 0 else ""
        text += f"{p['icon']} <b>{p['name']}</b> {qty_text} - ⭐{p['value']} | {p['probability']}%\n"
        kb.append([types.InlineKeyboardButton(text=f"{p['icon']} {p['name']}", callback_data=f"prize_view_slot_{p['id']}")])
    
    kb.extend([
        [types.InlineKeyboardButton(text="➕ Добавить вручную", callback_data="prize_add_manual_slot"),
         types.InlineKeyboardButton(text="🔗 Из Fragment", callback_data="prize_add_link_slot")],
        [types.InlineKeyboardButton(text="◀️ Назад", callback_data="admin_slots")]
    ])
    
    await cb.message.edit_text(text, reply_markup=types.InlineKeyboardMarkup(inline_keyboard=kb), parse_mode="HTML")

@admin_router.callback_query(F.data.startswith("prize_view_"))
async def prize_view(cb: types.CallbackQuery):
    if not is_admin(cb.from_user.id): return
    
    parts = cb.data.split("_")
    prize_type = parts[2]
    prize_id = int(parts[3])
    
    table = 'slot_prizes' if prize_type == 'slot' else ('roulette_prizes' if prize_type == 'roulette' else 'egg_prizes')
    conn = get_db(); cur = conn.cursor(cursor_factory=RealDictCursor)
    cur.execute(f"SELECT * FROM {table} WHERE id = %s", (prize_id,))
    p = cur.fetchone(); conn.close()
    
    text = f"🎁 <b>{p['name']}</b>\n\n"
    text += f"Иконка: {p['icon']}\n"
    text += f"Цена: ⭐ {p['value']}\n"
    text += f"Вероятность: {p['probability']}%\n"
    text += f"Количество: {p['quantity'] if p['quantity'] >= 0 else '∞'}\n"
    text += f"Редкость: {p.get('rarity', 'common')}\n"
    if p['quantity'] >= 0:
        text += f"Порог уведомления: {p['min_quantity_alert']}\n"
    
    # Формируем кнопки
    buttons = [
        [types.InlineKeyboardButton(text="✏️ Редактировать", callback_data=f"prize_edit_{prize_type}_{prize_id}"),
         types.InlineKeyboardButton(text="📦 Запас", callback_data=f"prize_qty_{prize_type}_{prize_id}")],
    ]
    
    # Если есть изображение - добавляем кнопку просмотра
    if p.get('image_url'):
        text += f"🖼 Изображение: Есть\n"
        buttons.append([types.InlineKeyboardButton(text="🖼️ Показать изображение", callback_data=f"prize_show_image_{prize_type}_{prize_id}")])
    else:
        text += f"🖼 Изображение: Нет\n"
    
    buttons.extend([
        [types.InlineKeyboardButton(text="🗑 Удалить", callback_data=f"prize_delete_{prize_type}_{prize_id}"),
         types.InlineKeyboardButton(text="◀️ Назад", callback_data=f"{prize_type}_prizes")]
    ])
    
    kb = types.InlineKeyboardMarkup(inline_keyboard=buttons)
    await cb.message.edit_text(text, reply_markup=kb, parse_mode="HTML")

@admin_router.callback_query(F.data.startswith("prize_show_image_"))
async def prize_show_image(cb: types.CallbackQuery):
    if not is_admin(cb.from_user.id): return
    await cb.answer()
    
    parts = cb.data.split("_")
    prize_type = parts[3]
    prize_id = int(parts[4])
    
    # Получаем приз
    conn = get_db()
    cur = conn.cursor()
    try:
        if prize_type == "slot":
            cur.execute("SELECT image_url FROM slot_prizes WHERE id = %s", (prize_id,))
        elif prize_type == "roulette":
            cur.execute("SELECT image_url FROM roulette_prizes WHERE id = %s", (prize_id,))
        elif prize_type == "egg":
            cur.execute("SELECT image_url FROM egg_prizes WHERE id = %s", (prize_id,))
        else:
            await cb.message.answer("❌ Неизвестный тип приза")
            return
        
        row = cur.fetchone()
        if not row or not row[0]:
            await cb.message.answer("❌ Изображение не найдено")
            return
        
        image_url = row[0]
        caption = f"🖼 Изображение приза #{prize_id}"
        
        # Отправляем изображение
        try:
            # 1. Если это локальный путь (начинается с /uploads/)
            if image_url.startswith('/uploads/'):
                local_file_path = f"/app{image_url}"
                
                # Специальная обработка для .tgs в Telegram
                if image_url.lower().endswith('.tgs'):
                    # Пытаемся найти сконвертированный GIF
                    gif_path = local_file_path.replace('.tgs', '.gif')
                    if os.path.exists(gif_path):
                        await cb.message.answer_animation(
                            animation=types.FSInputFile(gif_path),
                            caption=f"{caption} (GIF версия)"
                        )
                        return
                    # Если GIF нет, пробуем PNG
                    png_path = local_file_path.replace('.tgs', '.png')
                    if os.path.exists(png_path):
                        await cb.message.answer_photo(
                            photo=types.FSInputFile(png_path),
                            caption=f"{caption} (Static версия)"
                        )
                        return
                    # Если ничего нет - ошибка
                    await cb.message.answer(f"❌ Файл .tgs не может быть отображен в Telegram напрямую. Сконвертированные версии не найдены.")
                    return

                if os.path.exists(local_file_path):
                    # Для GIF используем answer_animation
                    if image_url.lower().endswith('.gif'):
                        await cb.message.answer_animation(
                            animation=types.FSInputFile(local_file_path),
                            caption=caption
                        )
                    else:
                        await cb.message.answer_photo(
                            photo=types.FSInputFile(local_file_path),
                            caption=caption
                        )
                else:
                    await cb.message.answer(f"❌ Файл не найден на сервере: {image_url}")
            
            # 2. Если это прямая ссылка на Telegram API (старые призы)
            elif "api.telegram.org/file/bot" in image_url:
                await cb.message.answer(
                    f"⚠️ Этот приз был создан до включения локального хранения.\n\n"
                    f"💡 <b>Пожалуйста, отредактируйте приз и загрузите изображение заново</b>, "
                    f"чтобы оно сохранилось на сервере и отображалось в приложении.\n\n"
                    f"🔗 Старая ссылка: {image_url}",
                    parse_mode="HTML"
                )
            
            # 3. Если это обычный внешний URL
            elif image_url.startswith('http'):
                await cb.message.answer_photo(
                    photo=image_url,
                    caption=caption
                )
            else:
                await cb.message.answer(f"🖼 Изображение: {image_url}")
                
        except Exception as e:
            await cb.message.answer(f"❌ Ошибка отображения медиа:\n{image_url}\n\nОшибка: {str(e)}")
    finally:
        cur.close()
        conn.close()

@admin_router.callback_query(F.data.startswith("prize_edit_"))
async def prize_edit_start(cb: types.CallbackQuery, state: FSMContext):
    if not is_admin(cb.from_user.id): return
    
    parts = cb.data.split("_")
    prize_type = parts[2]
    prize_id = int(parts[3])
    
    await state.update_data(edit_type=prize_type, edit_id=prize_id)
    
    kb = types.InlineKeyboardMarkup(inline_keyboard=[
        [types.InlineKeyboardButton(text="📝 Название", callback_data="prizeedit_name"),
         types.InlineKeyboardButton(text="🎨 Иконка", callback_data="prizeedit_icon")],
        [types.InlineKeyboardButton(text="⭐ Цена", callback_data="prizeedit_value"),
         types.InlineKeyboardButton(text="🎲 Вероятность", callback_data="prizeedit_prob")],
        [types.InlineKeyboardButton(text="📦 Количество", callback_data="prizeedit_quantity"),
         types.InlineKeyboardButton(text="🌈 Редкость", callback_data="prizeedit_rarity")],
        [types.InlineKeyboardButton(text="🖼 Изображение", callback_data="prizeedit_image"),
         types.InlineKeyboardButton(text="🔔 Порог", callback_data="prizeedit_alert")],
        [types.InlineKeyboardButton(text="◀️ Отмена", callback_data=f"prize_view_{prize_type}_{prize_id}")]
    ])
    await cb.message.edit_text("Что хотите изменить?", reply_markup=kb)

@admin_router.callback_query(F.data.startswith("prizeedit_"))
async def prize_edit_field(cb: types.CallbackQuery, state: FSMContext):
    if not is_admin(cb.from_user.id): return
    
    field = cb.data.split("_")[1]
    data = await state.get_data()
    
    await state.update_data(edit_field=field)
    await state.set_state(PrizeStates.edit_value)
    
    field_names = {
        'name': 'название',
        'icon': 'иконку', 
        'value': 'цену (в звёздах)',
        'prob': 'вероятность (0-100)',
        'qty': 'количество (-1 = безлимит)',
        'alert': 'порог уведомления',
        'image': 'изображение'
    }
    
    if field == 'rarity':
        kb = types.InlineKeyboardMarkup(inline_keyboard=[
            [types.InlineKeyboardButton(text="⚪ Common", callback_data="prizerar_common"),
             types.InlineKeyboardButton(text="🔵 Rare", callback_data="prizerar_rare")],
            [types.InlineKeyboardButton(text="🟣 Epic", callback_data="prizerar_epic"),
             types.InlineKeyboardButton(text="🟠 Legendary", callback_data="prizerar_legendary")],
            [types.InlineKeyboardButton(text="◀️ Отмена", callback_data="admin_back")]
        ])
        await cb.message.edit_text("Выберите новую редкость приза:", reply_markup=kb)
        return

    if field == 'image':
        await cb.message.edit_text(
            "📸 Отправьте изображение или GIF:\n\n"
            "• Фото (jpg, png)\n"
            "• GIF анимация\n"
            "• Стикер (.tgs, .webp)\n"
            "• URL изображения\n"
            "• /skip - удалить изображение"
        )
    else:
        await cb.message.edit_text(f"Введите новое значение ({field_names.get(field, field)}):\n\n💡 /cancel - отмена")

@admin_router.callback_query(F.data.startswith("prizerar_"))
async def prize_edit_rarity_save(cb: types.CallbackQuery, state: FSMContext):
    rarity = cb.data.split("_")[1]
    data = await state.get_data()
    prize_type = data['edit_type']
    prize_id = data['edit_id']
    
    table = 'slot_prizes' if prize_type == 'slot' else 'roulette_prizes' if prize_type == 'roulette' else 'egg_prizes'
    
    try:
        conn = get_db(); cur = conn.cursor()
        cur.execute(f"UPDATE {table} SET rarity = %s WHERE id = %s", (rarity, prize_id))
        conn.commit(); conn.close()
        
        log_action(cb.from_user.id, 'edit_prize', prize_type, prize_id, {'rarity': rarity})
        await cb.message.edit_text(f"✅ Редкость обновлена на: {rarity}")
    except Exception as e:
        await cb.message.edit_text(f"❌ Ошибка: {e}")
    
    await state.clear()

@admin_router.message(PrizeStates.edit_value, or_f(F.photo, F.sticker, F.animation, F.document, Command("skip"), F.text == "/skip", F.text))
async def prize_edit_save(msg: types.Message, state: FSMContext):
    data = await state.get_data()
    prize_type = data['edit_type']
    prize_id = data['edit_id']
    field = data['edit_field']
    
    # Обработка изображения (фото/GIF/стикер)
    if field == 'image':
        file_id = None
        is_tgs = False
        
        if msg.photo:
            file_id = msg.photo[-1].file_id
        elif msg.animation:
            file_id = msg.animation.file_id
        elif msg.sticker:
            file_id = msg.sticker.file_id
            is_tgs = msg.sticker.is_animated or msg.sticker.is_video
        elif msg.document:
            file_id = msg.document.file_id
            is_tgs = msg.document.mime_type == 'application/x-tgsticker' or (msg.document.file_name and msg.document.file_name.endswith('.tgs'))
            
        if file_id:
            await msg.answer("⏳ Сохраняем и конвертируем...")
            value = await download_and_save_image(msg.bot, file_id, is_tgs=is_tgs)
            if value is None:
                await msg.answer("❌ Не удалось сохранить файл")
                return
        elif msg.text == '/skip' or (msg.text and msg.text.startswith('/skip')):
            value = None
        elif msg.text and (msg.text.startswith('http://') or msg.text.startswith('https://')):
            value = msg.text
        else:
            await msg.answer("❌ Отправьте фото, GIF, стикер или /skip")
            return
    else:
        value = msg.text
    
    field_map = {
        'name': 'name',
        'icon': 'icon',
        'value': 'value',
        'prob': 'probability',
        'quantity': 'quantity',
        'qty': 'quantity',
        'alert': 'min_quantity_alert',
        'image': 'image_url'
    }
    db_field = field_map.get(field)
    
    try:
        # Конвертируем в нужный тип
        if field in ['value', 'qty', 'alert']:
            value = int(value)
        elif field == 'prob':
            value = float(value)
        
        table = 'slot_prizes' if prize_type == 'slot' else ('roulette_prizes' if prize_type == 'roulette' else 'egg_prizes')
        
        conn = get_db(); cur = conn.cursor()
        
        if value is None and field == 'image':
            # Удалить изображение
            cur.execute(f"UPDATE {table} SET {db_field} = NULL WHERE id = %s", (prize_id,))
        else:
            cur.execute(f"UPDATE {table} SET {db_field} = %s WHERE id = %s", (value, prize_id))
        
        conn.commit(); conn.close()
        
        log_action(msg.from_user.id, 'edit_prize', prize_type, prize_id, {field: str(value) if value else 'removed'})
        await state.clear()
        
        # Показываем успешное обновление с кнопкой возврата
        kb = types.InlineKeyboardMarkup(inline_keyboard=[
            [types.InlineKeyboardButton(text="◀️ К призу", callback_data=f"prize_view_{prize_type}_{prize_id}")],
            [types.InlineKeyboardButton(text="🏠 В админку", callback_data="admin_back")]
        ])
        await msg.answer(f"✅ Обновлено!", reply_markup=kb)
    except ValueError:
        await msg.answer("❌ Неверный формат данных")
    except Exception as e:
        await msg.answer(f"❌ Ошибка: {e}")

@admin_router.callback_query(F.data == "prize_add_manual_slot")
async def prize_add_manual_slot_start(cb: types.CallbackQuery, state: FSMContext):
    if not is_admin(cb.from_user.id): return
    
    await state.update_data(prize_type='slot', add_method='manual')
    conn = get_db(); cur = conn.cursor(cursor_factory=RealDictCursor)
    cur.execute("SELECT id, name, icon FROM slot_machines WHERE is_active = true ORDER BY id DESC")
    slots = cur.fetchall(); conn.close()
    
    kb = [[types.InlineKeyboardButton(text=f"{s['icon']} {s['name']}", callback_data=f"prizemanual_slot_{s['id']}")] for s in slots]
    kb.append([types.InlineKeyboardButton(text="◀️ Отмена", callback_data="slot_prizes")])
    
    await cb.message.edit_text("Выберите слот для добавления приза:", reply_markup=types.InlineKeyboardMarkup(inline_keyboard=kb))

@admin_router.callback_query(F.data == "prize_add_link_slot")
async def prize_add_link_start(cb: types.CallbackQuery, state: FSMContext):
    if not is_admin(cb.from_user.id): return
    
    await state.update_data(prize_type='slot')
    conn = get_db(); cur = conn.cursor(cursor_factory=RealDictCursor)
    cur.execute("SELECT id, name, icon FROM slot_machines WHERE is_active = true ORDER BY id DESC")
    slots = cur.fetchall(); conn.close()
    
    kb = [[types.InlineKeyboardButton(text=f"{s['icon']} {s['name']}", callback_data=f"prizelink_slot_{s['id']}")] for s in slots]
    kb.append([types.InlineKeyboardButton(text="◀️ Отмена", callback_data="slot_prizes")])
    
    await cb.message.edit_text("Выберите слот:", reply_markup=types.InlineKeyboardMarkup(inline_keyboard=kb))

@admin_router.callback_query(F.data.startswith("prizemanual_"))
async def prize_manual_selected(cb: types.CallbackQuery, state: FSMContext):
    parts = cb.data.split("_")
    prize_type = parts[1]
    game_id = int(parts[2])
    
    await state.update_data(game_id=game_id, prize_type=prize_type)
    await state.set_state(PrizeStates.name)
    await cb.message.edit_text("Введите название приза:")

@admin_router.callback_query(F.data.startswith("prizelink_"))
async def prize_link_selected(cb: types.CallbackQuery, state: FSMContext):
    parts = cb.data.split("_")
    prize_type = parts[1]
    game_id = int(parts[2])
    
    await state.update_data(game_id=game_id, prize_type=prize_type)
    await state.set_state(PrizeStates.link)
    await cb.message.edit_text("Отправьте ссылку на NFT с Fragment.com:")

@admin_router.message(PrizeStates.link)
async def prize_link_parse(msg: types.Message, state: FSMContext):
    data = await state.get_data()
    
    await msg.answer("⏳ Парсим данные с Fragment...")
    nft = parse_fragment_nft(msg.text)
    if nft.get('error'):
        await msg.answer(f"❌ Ошибка парсинга: {nft['error']}")
        await state.clear()
        return
    
    # Рекомендованная цена (1 TON = 400 Stars)
    suggested_price = int(nft['price_ton'] * 400)
    await state.update_data(nft_data=nft, suggested_price=suggested_price)
    
    await state.set_state(PrizeStates.link_price)
    await msg.answer(
        f"✅ Найдено: <b>{nft['name']}</b>\n"
        f"Текущая цена: {nft['price_ton']} TON\n\n"
        f"💰 Введите цену в <b>звёздах</b> (рекомендуемая: {suggested_price}):",
        parse_mode="HTML"
    )

@admin_router.message(PrizeStates.link_price)
async def prize_link_price(msg: types.Message, state: FSMContext):
    try:
        price = int(msg.text)
        await state.update_data(stars_price=price)
        await state.set_state(PrizeStates.link_qty)
        await msg.answer("📦 Введите количество (или -1 для бесконечно):")
    except ValueError:
        await msg.answer("❌ Введите целое число (цену в звёздах)")

@admin_router.message(PrizeStates.link_qty)
async def prize_link_save(msg: types.Message, state: FSMContext):
    data = await state.get_data()
    nft = data['nft_data']
    stars_price = data['stars_price']
    
    try:
        qty = int(msg.text)
        
        # Определяем таблицу и поле ID
        if data['prize_type'] == 'slot':
            table = 'slot_prizes'
            id_field = 'slot_machine_id'
        elif data['prize_type'] == 'roulette':
            table = 'roulette_prizes'
            id_field = 'roulette_id'
        else: # egg
            table = 'egg_prizes'
            id_field = 'egg_id'
        
        conn = get_db(); cur = conn.cursor()
        cur.execute(f"""
            INSERT INTO {table} ({id_field}, name, icon, value, probability, quantity, min_quantity_alert, rarity)
            VALUES (%s, %s, %s, %s, %s, %s, %s, 'epic') RETURNING id
        """, (data['game_id'], nft['name'], '🎁', stars_price, 10, qty, 5))
        prize_id = cur.fetchone()[0]
        conn.commit(); conn.close()
        
        log_action(msg.from_user.id, 'create_prize_from_fragment', data['prize_type'], prize_id, {**nft, 'stars': stars_price})
        await msg.answer(f"✅ Приз добавлен! ID: {prize_id}\nЦена: ⭐ {stars_price}")
    except Exception as e:
        await msg.answer(f"❌ Ошибка: {e}")
    
    await state.clear()

# Ручное добавление приза
@admin_router.message(PrizeStates.name)
async def prize_manual_name(msg: types.Message, state: FSMContext):
    await state.update_data(name=msg.text)
    await state.set_state(PrizeStates.icon)
    await msg.answer("Введите иконку (эмодзи):")

@admin_router.message(PrizeStates.icon)
async def prize_manual_icon(msg: types.Message, state: FSMContext):
    await state.update_data(icon=msg.text)
    await state.set_state(PrizeStates.value)
    
    # Проверяем если иконка - звёзды
    star_icons = ['⭐', '💰', '💫', '✨', '🌟']
    hint = ""
    if msg.text in star_icons:
        hint = "\n\n💡 Вы выбрали иконку звёзд! Укажите количество звёзд, которое будет начислено на баланс при выигрыше."
    
    await msg.answer(f"Введите ценность приза в звёздах:{hint}")

@admin_router.message(PrizeStates.value)
async def prize_manual_value(msg: types.Message, state: FSMContext):
    try:
        value = int(msg.text)
        await state.update_data(value=value)
        await state.set_state(PrizeStates.prob)
        await msg.answer("Введите вероятность выпадения (%):")
    except:
        await msg.answer("❌ Введите число!")

@admin_router.message(PrizeStates.prob)
async def prize_manual_prob(msg: types.Message, state: FSMContext):
    try:
        prob = float(msg.text)
        await state.update_data(prob=prob)
        
        kb = types.InlineKeyboardMarkup(inline_keyboard=[
            [types.InlineKeyboardButton(text="⚪ Common", callback_data="rar_common"),
             types.InlineKeyboardButton(text="🔵 Rare", callback_data="rar_rare")],
            [types.InlineKeyboardButton(text="🟣 Epic", callback_data="rar_epic"),
             types.InlineKeyboardButton(text="🟠 Legendary", callback_data="rar_legendary")]
        ])
        await msg.answer("Выберите редкость приза:", reply_markup=kb)
        await state.set_state(PrizeStates.rarity)
    except:
        await msg.answer("❌ Введите число!")

@admin_router.callback_query(PrizeStates.rarity, F.data.startswith("rar_"))
async def prize_manual_rarity(cb: types.CallbackQuery, state: FSMContext):
    rarity = cb.data.split("_")[1]
    await state.update_data(rarity=rarity)
    await state.set_state(PrizeStates.qty)
    await cb.message.edit_text("Введите количество (-1 для бесконечно):")

@admin_router.message(PrizeStates.link_qty)
async def prize_link_qty(msg: types.Message, state: FSMContext):
    try:
        qty = int(msg.text)
        await state.update_data(qty=qty)
        await state.set_state(PrizeStates.image)
        await msg.answer("🖼 Почти готово! Теперь отправьте изображение/стикер для этого NFT (или /skip):")
    except ValueError:
        await msg.answer("❌ Введите целое число")

@admin_router.message(PrizeStates.image, or_f(F.photo, F.sticker, F.animation, F.document, Command("skip"), F.text == "/skip"))
async def prize_manual_save(msg: types.Message, state: FSMContext, bot: Bot):
    image_url = None
    if msg.text == "/skip" or (msg.text and msg.text.startswith('/skip')):
        image_url = None
    else:
        file_id = None
        is_tgs = False
        
        if msg.photo:
            file_id = msg.photo[-1].file_id
        elif msg.sticker:
            file_id = msg.sticker.file_id
            is_tgs = msg.sticker.is_video or msg.sticker.is_animated
        elif msg.animation:
            file_id = msg.animation.file_id
        elif msg.document:
            file_id = msg.document.file_id
            is_tgs = msg.document.mime_type == 'application/x-tgsticker' or msg.document.file_name.endswith('.tgs')
        
        if file_id:
            await msg.answer("⏳ Сохраняем и конвертируем изображение...")
            image_url = await download_and_save_image(bot, file_id, is_tgs)
        else:
            if msg.text and not msg.text.startswith('/'):
                return # Игнорируем обычный текст
            await msg.answer("❌ Отправьте фото, стикер, GIF или /skip")
            return

    data = await state.get_data()
    
    # Если это было добавление через Fragment
    if 'nft_data' in data:
        name = data['nft_data']['name']
        value = data['stars_price']
        rarity = 'epic' # По умолчанию для NFT
        icon = '🎁'
        prob = 10
        qty = data['qty']
    else:
        name = data['name']
        value = data['value']
        rarity = data.get('rarity', 'common')
        icon = data['icon']
        prob = data['prob']
        qty = data['qty']

    try:
        # Определяем таблицу и поле ID
        if data['prize_type'] == 'slot':
            table = 'slot_prizes'
            id_field = 'slot_machine_id'
        elif data['prize_type'] == 'roulette':
            table = 'roulette_prizes'
            id_field = 'roulette_id'
        else: # egg
            table = 'egg_prizes'
            id_field = 'egg_id'
        
        conn = get_db(); cur = conn.cursor()
        cur.execute(f"""
            INSERT INTO {table} ({id_field}, name, icon, value, probability, quantity, min_quantity_alert, rarity, image_url)
            VALUES (%s, %s, %s, %s, %s, %s, %s, %s, %s) RETURNING id
        """, (data['game_id'], name, icon, value, prob, qty, 5, rarity, image_url))
        prize_id = cur.fetchone()[0]
        conn.commit(); conn.close()
        
        log_action(msg.from_user.id, f'create_prize_{data["prize_type"]}', data['prize_type'], prize_id, data)
        await msg.answer(f"✅ Приз добавлен! ID: {prize_id}\n\n{name}\nРедкость: {rarity}")
    except Exception as e:
        await msg.answer(f"❌ Ошибка: {e}")
    
    await state.clear()

# ===== УПРАВЛЕНИЕ ЗАПАСАМИ =====
@admin_router.callback_query(F.data == "admin_inventory")
async def inventory_menu(cb: types.CallbackQuery):
    if not is_admin(cb.from_user.id): return
    
    conn = get_db(); cur = conn.cursor(cursor_factory=RealDictCursor)
    
    cur.execute("SELECT COUNT(*) as cnt FROM slot_prizes WHERE quantity >= 0 AND quantity <= min_quantity_alert")
    low_slot = cur.fetchone()['cnt']
    cur.execute("SELECT COUNT(*) as cnt FROM roulette_prizes WHERE quantity >= 0 AND quantity <= min_quantity_alert")
    low_roulette = cur.fetchone()['cnt']
    
    cur.execute("SELECT COUNT(*) as cnt FROM slot_prizes WHERE quantity = 0")
    zero_slot = cur.fetchone()['cnt']
    cur.execute("SELECT COUNT(*) as cnt FROM roulette_prizes WHERE quantity = 0")
    zero_roulette = cur.fetchone()['cnt']
    
    conn.close()
    
    low_total = low_slot + low_roulette
    zero_total = zero_slot + zero_roulette
    
    text = f"📦 <b>УПРАВЛЕНИЕ ЗАПАСАМИ</b>\n\n"
    text += f"⚠️ Низкий остаток: {low_total}\n"
    text += f"🔴 Нулевой остаток: {zero_total}\n"
    
    kb = types.InlineKeyboardMarkup(inline_keyboard=[
        [types.InlineKeyboardButton(text="🔍 Все призы", callback_data="inv_all"),
         types.InlineKeyboardButton(text="⚠️ Низкий остаток", callback_data="inv_low")],
        [types.InlineKeyboardButton(text="🔴 Нулевой остаток", callback_data="inv_zero"),
         types.InlineKeyboardButton(text="◀️ Назад", callback_data="admin_back")]
    ])
    
    await cb.message.edit_text(text, reply_markup=kb, parse_mode="HTML")

@admin_router.callback_query(F.data.startswith("inv_"))
async def inventory_list(cb: types.CallbackQuery):
    if not is_admin(cb.from_user.id): return
    
    filter_type = cb.data.split("_")[1]
    
    conn = get_db(); cur = conn.cursor(cursor_factory=RealDictCursor)
    
    where = ""
    if filter_type == "low":
        where = "WHERE quantity >= 0 AND quantity <= min_quantity_alert"
    elif filter_type == "zero":
        where = "WHERE quantity = 0"
    else:
        where = "WHERE quantity >= 0"
    
    cur.execute(f"""
        SELECT 'slot' as type, id, name, icon, quantity, min_quantity_alert
        FROM slot_prizes {where}
        UNION ALL
        SELECT 'roulette', id, name, icon, quantity, min_quantity_alert
        FROM roulette_prizes {where}
        ORDER BY quantity ASC LIMIT 20
    """)
    prizes = cur.fetchall(); conn.close()
    
    if not prizes:
        await cb.answer("Призов не найдено", show_alert=True)
        return
    
    text = "📦 <b>ПРИЗЫ</b>\n\n"
    kb = []
    
    for p in prizes:
        emoji = "🔴" if p['quantity'] == 0 else "🟡" if p['quantity'] <= p['min_quantity_alert'] else "🟢"
        text += f"{emoji} {p['icon']} {p['name']} - Остаток: {p['quantity']}\n"
        kb.append([types.InlineKeyboardButton(text=f"{p['icon']} {p['name']} ({p['quantity']})", 
                                               callback_data=f"inv_prize_{p['type']}_{p['id']}")])
    
    kb.append([types.InlineKeyboardButton(text="◀️ Назад", callback_data="admin_inventory")])
    await cb.message.edit_text(text, reply_markup=types.InlineKeyboardMarkup(inline_keyboard=kb), parse_mode="HTML")

@admin_router.callback_query(F.data.startswith("inv_prize_"))
async def inventory_prize(cb: types.CallbackQuery, state: FSMContext):
    if not is_admin(cb.from_user.id): return
    
    parts = cb.data.split("_")
    prize_type = parts[2]
    prize_id = int(parts[3])
    
    await state.update_data(prize_type=prize_type, prize_id=prize_id)
    
    table = 'slot_prizes' if prize_type == 'slot' else 'roulette_prizes'
    conn = get_db(); cur = conn.cursor(cursor_factory=RealDictCursor)
    cur.execute(f"SELECT * FROM {table} WHERE id = %s", (prize_id,))
    p = cur.fetchone(); conn.close()
    
    text = f"📦 <b>{p['name']}</b>\n\n"
    text += f"Текущее количество: {p['quantity']}\n"
    text += f"Порог уведомления: {p['min_quantity_alert']}\n"
    
    kb = types.InlineKeyboardMarkup(inline_keyboard=[
        [types.InlineKeyboardButton(text="➕ Добавить", callback_data="invact_add"),
         types.InlineKeyboardButton(text="✏️ Установить", callback_data="invact_set")],
        [types.InlineKeyboardButton(text="📊 История", callback_data=f"inv_history_{prize_type}_{prize_id}"),
         types.InlineKeyboardButton(text="◀️ Назад", callback_data=f"inv_{'low' if p['quantity'] <= p['min_quantity_alert'] else 'all'}")]
    ])
    
    await cb.message.edit_text(text, reply_markup=kb, parse_mode="HTML")

@admin_router.callback_query(F.data.startswith("invact_"))
async def inventory_action(cb: types.CallbackQuery, state: FSMContext):
    action = cb.data.split("_")[1]
    await state.update_data(action=action)
    await state.set_state(InventoryStates.amount)
    
    action_text = "добавить" if action == "add" else "установить"
    await cb.message.edit_text(f"Введите количество для {action_text}:")

@admin_router.message(InventoryStates.amount)
async def inventory_save(msg: types.Message, state: FSMContext):
    data = await state.get_data()
    
    try:
        amount = int(msg.text)
        prize_type = data['prize_type']
        prize_id = data['prize_id']
        
        if data['action'] == 'add':
            table = 'slot_prizes' if prize_type == 'slot' else ('roulette_prizes' if prize_type == 'roulette' else 'egg_prizes')
            conn = get_db(); cur = conn.cursor()
            cur.execute(f"SELECT quantity FROM {table} WHERE id = %s", (prize_id,))
            current = cur.fetchone()[0]
            conn.close()
            new_qty = current + amount
        else:
            new_qty = amount
        
        success = update_quantity(prize_type, prize_id, new_qty, msg.from_user.id, data['action'])
        
        if success:
            await msg.answer(f"✅ Обновлено! Новое количество: {new_qty}")
        else:
            await msg.answer("❌ Ошибка обновления")
    except Exception as e:
        await msg.answer(f"❌ Ошибка: {e}")
    
    await state.clear()

# ===== ПОЛЬЗОВАТЕЛИ =====
@admin_router.callback_query(F.data == "admin_users")
async def users_menu(cb: types.CallbackQuery):
    if not is_admin(cb.from_user.id): return
    
    conn = get_db(); cur = conn.cursor(cursor_factory=RealDictCursor)
    cur.execute("SELECT COUNT(*) as cnt FROM users")
    total = cur.fetchone()['cnt']
    cur.execute("SELECT COUNT(*) as cnt FROM users WHERE created_at > NOW() - INTERVAL '24 hours'")
    new_24h = cur.fetchone()['cnt']
    cur.execute("SELECT COUNT(*) as cnt FROM users WHERE is_banned = true")
    banned = cur.fetchone()['cnt']
    conn.close()
    
    text = f"👥 <b>ПОЛЬЗОВАТЕЛИ</b>\n\n"
    text += f"Всего: {total}\n"
    text += f"Новых за 24ч: {new_24h}\n"
    text += f"Забанено: {banned}\n"
    
    kb = types.InlineKeyboardMarkup(inline_keyboard=[
        [types.InlineKeyboardButton(text="📋 Список", callback_data="users_list_0"),
         types.InlineKeyboardButton(text="🔍 Поиск", callback_data="users_search")],
        [types.InlineKeyboardButton(text="◀️ Назад", callback_data="admin_back")]
    ])
    
    await cb.message.edit_text(text, reply_markup=kb, parse_mode="HTML")

@admin_router.callback_query(F.data.startswith("users_list_"))
async def users_list(cb: types.CallbackQuery):
    if not is_admin(cb.from_user.id): return
    
    page = int(cb.data.split("_")[2])
    offset = page * 10
    
    conn = get_db(); cur = conn.cursor(cursor_factory=RealDictCursor)
    cur.execute("SELECT * FROM users ORDER BY id DESC LIMIT 10 OFFSET %s", (offset,))
    users = cur.fetchall()
    cur.execute("SELECT COUNT(*) as cnt FROM users")
    total = cur.fetchone()['cnt']
    conn.close()
    
    text = f"👥 <b>ПОЛЬЗОВАТЕЛИ</b> (стр. {page + 1})\n\n"
    kb = []
    
    for u in users:
        status = "🚫" if u.get('is_banned') else "✅"
        text += f"{status} {u['first_name']} (@{u.get('username', 'нет')}) - ⭐{u['stars']}\n"
        kb.append([types.InlineKeyboardButton(text=f"{u['first_name']} (ID: {u['telegram_id']})", 
                                               callback_data=f"user_view_{u['telegram_id']}")])
    
    nav = []
    if page > 0:
        nav.append(types.InlineKeyboardButton(text="◀️", callback_data=f"users_list_{page-1}"))
    if (page + 1) * 10 < total:
        nav.append(types.InlineKeyboardButton(text="▶️", callback_data=f"users_list_{page+1}"))
    if nav:
        kb.append(nav)
    
    kb.append([types.InlineKeyboardButton(text="◀️ Назад", callback_data="admin_users")])
    await cb.message.edit_text(text, reply_markup=types.InlineKeyboardMarkup(inline_keyboard=kb), parse_mode="HTML")

@admin_router.callback_query(F.data.startswith("user_view_"))
async def user_view(cb: types.CallbackQuery):
    if not is_admin(cb.from_user.id): return
    
    user_id = cb.data.split("_")[2]  # ✅ Оставляем как строку!
    
    conn = get_db(); cur = conn.cursor(cursor_factory=RealDictCursor)
    cur.execute("SELECT * FROM users WHERE telegram_id = %s", (str(user_id),))
    u = cur.fetchone()
    
    cur.execute("SELECT COUNT(*) as cnt FROM user_prizes WHERE user_id = %s", (str(user_id),))
    inv_count = cur.fetchone()['cnt']
    
    conn.close()
    
    text = f"👤 <b>{u['first_name']}</b>\n\n"
    text += f"ID: {u['telegram_id']}\n"
    text += f"Username: @{u.get('username', 'нет')}\n"
    text += f"Звёзды: ⭐ {u['stars']}\n"
    text += f"Tickets: 🎫 {u.get('tickets', 0)}\n"
    text += f"Инвентарь: {inv_count} предметов\n"
    text += f"Рефералов: {u.get('referral_count', 0)}\n"
    text += f"Регистрация: {u['created_at'].strftime('%d.%m.%Y')}\n"
    
    if u.get('is_banned'):
        text += f"\n🚫 ЗАБАНЕН\nПричина: {u.get('ban_reason', '-')}\n"
    
    kb = types.InlineKeyboardMarkup(inline_keyboard=[
        [types.InlineKeyboardButton(text="💰 Изменить баланс", callback_data=f"user_balance_{user_id}"),
         types.InlineKeyboardButton(text="📊 Статистика", callback_data=f"user_stats_{user_id}")],
        [types.InlineKeyboardButton(text="🚫 Бан" if not u.get('is_banned') else "✅ Разбан", 
                                     callback_data=f"user_ban_{user_id}" if not u.get('is_banned') else f"user_unban_{user_id}")],
        [types.InlineKeyboardButton(text="◀️ Назад", callback_data="users_list_0")]
    ])
    
    await cb.message.edit_text(text, reply_markup=kb, parse_mode="HTML")

@admin_router.callback_query(F.data.startswith("user_balance_"))
async def user_balance_edit(cb: types.CallbackQuery, state: FSMContext):
    if not is_admin(cb.from_user.id): return
    
    user_id = cb.data.split("_")[2]
    await state.update_data(user_id=user_id)
    await state.set_state(UserStates.action)
    
    kb = types.InlineKeyboardMarkup(inline_keyboard=[
        [types.InlineKeyboardButton(text="➕ Добавить звёзды", callback_data="balance_add_stars"),
         types.InlineKeyboardButton(text="➖ Убрать звёзды", callback_data="balance_remove_stars")],
        [types.InlineKeyboardButton(text="🎫 Добавить билеты", callback_data="balance_add_tickets"),
         types.InlineKeyboardButton(text="◀️ Отмена", callback_data=f"user_view_{user_id}")]
    ])
    
    await cb.message.edit_text("💰 <b>Изменение баланса</b>\n\nВыберите действие:", reply_markup=kb, parse_mode="HTML")

@admin_router.callback_query(F.data.startswith("balance_"))
async def balance_action(cb: types.CallbackQuery, state: FSMContext):
    if not is_admin(cb.from_user.id): return
    
    action = cb.data.split("_", 1)[1]  # add_stars, remove_stars, add_tickets
    await state.update_data(action=action)
    await state.set_state(UserStates.value)
    
    action_text = {
        'add_stars': 'добавить звёзд ⭐',
        'remove_stars': 'убрать звёзд ⭐',
        'add_tickets': 'добавить билетов 🎫'
    }
    
    await cb.message.edit_text(f"Сколько {action_text.get(action, '')}?\n\nВведите число:", parse_mode="HTML")

@admin_router.message(UserStates.value)
async def balance_value_input(msg: types.Message, state: FSMContext):
    if not is_admin(msg.from_user.id): return
    
    try:
        value = int(msg.text)
        if value <= 0:
            raise ValueError("Должно быть положительное число")
        
        data = await state.get_data()
        user_id = data['user_id']
        action = data['action']
        
        conn = get_db(); cur = conn.cursor(cursor_factory=RealDictCursor)
        
        if action == 'add_stars':
            cur.execute("UPDATE users SET stars = stars + %s WHERE telegram_id = %s RETURNING stars", (value, user_id))
            new_balance = cur.fetchone()['stars']
            log_action(msg.from_user.id, 'balance_change', 'user', user_id, {'action': 'add_stars', 'amount': value, 'new_balance': new_balance})
            result_text = f"✅ Добавлено {value} ⭐\nНовый баланс: {new_balance} ⭐"
        elif action == 'remove_stars':
            cur.execute("UPDATE users SET stars = GREATEST(0, stars - %s) WHERE telegram_id = %s RETURNING stars", (value, user_id))
            new_balance = cur.fetchone()['stars']
            log_action(msg.from_user.id, 'balance_change', 'user', user_id, {'action': 'remove_stars', 'amount': value, 'new_balance': new_balance})
            result_text = f"✅ Убрано {value} ⭐\nНовый баланс: {new_balance} ⭐"
        elif action == 'add_tickets':
            cur.execute("UPDATE users SET tickets = tickets + %s WHERE telegram_id = %s RETURNING tickets", (value, user_id))
            new_tickets = cur.fetchone()['tickets']
            log_action(msg.from_user.id, 'balance_change', 'user', user_id, {'action': 'add_tickets', 'amount': value, 'new_tickets': new_tickets})
            result_text = f"✅ Добавлено {value} 🎫\nНовый баланс: {new_tickets} 🎫"
        
        conn.commit()
        conn.close()
        
        await state.clear()
        
        kb = types.InlineKeyboardMarkup(inline_keyboard=[
            [types.InlineKeyboardButton(text="◀️ К пользователю", callback_data=f"user_view_{user_id}"),
             types.InlineKeyboardButton(text="🏠 В админку", callback_data="admin_back")]
        ])
        
        await msg.answer(result_text, reply_markup=kb, parse_mode="HTML")
        
    except ValueError as e:
        await msg.answer(f"❌ Ошибка: {e}\n\nВведите корректное положительное число:")

# ===== ВЫВОДЫ =====
@admin_router.callback_query(F.data == "admin_withdrawals")
async def withdrawals_menu(cb: types.CallbackQuery):
    if not is_admin(cb.from_user.id): return
    
    conn = get_db(); cur = conn.cursor(cursor_factory=RealDictCursor)
    cur.execute("SELECT status, COUNT(*) as cnt FROM withdrawal_requests GROUP BY status")
    stats = {row['status']: row['cnt'] for row in cur.fetchall()}
    conn.close()
    
    text = f"💳 <b>ВЫВОДЫ</b>\n\n"
    text += f"⏳ Ожидают: {stats.get('pending', 0)}\n"
    text += f"🔄 В обработке: {stats.get('processing', 0)}\n"
    text += f"✅ Выполнены: {stats.get('completed', 0)}\n"
    text += f"❌ Отклонены: {stats.get('rejected', 0)}\n"
    
    kb = types.InlineKeyboardMarkup(inline_keyboard=[
        [types.InlineKeyboardButton(text="⏳ Ожидают", callback_data="wdr_list_pending"),
         types.InlineKeyboardButton(text="✅ Выполнены", callback_data="wdr_list_completed")],
        [types.InlineKeyboardButton(text="❌ Отклонены", callback_data="wdr_list_rejected"),
         types.InlineKeyboardButton(text="◀️ Назад", callback_data="admin_back")]
    ])
    
    await cb.message.edit_text(text, reply_markup=kb, parse_mode="HTML")

@admin_router.callback_query(F.data.startswith("wdr_list_"))
async def withdrawals_list(cb: types.CallbackQuery):
    if not is_admin(cb.from_user.id): return
    
    status = cb.data.split("_")[2]
    
    conn = get_db(); cur = conn.cursor(cursor_factory=RealDictCursor)
    cur.execute("""
        SELECT w.*, u.first_name, u.username
        FROM withdrawal_requests w
        JOIN users u ON w.user_id = u.telegram_id::bigint
        WHERE w.status = %s
        ORDER BY w.created_at DESC LIMIT 20
    """, (status,))
    withdrawals = cur.fetchall(); conn.close()
    
    if not withdrawals:
        await cb.answer("Заявок нет", show_alert=True)
        return
    
    status_emoji = {'pending': '⏳', 'processing': '🔄', 'completed': '✅', 'rejected': '❌'}
    text = f"{status_emoji.get(status, '')} <b>ЗАЯВКИ</b>\n\n"
    kb = []
    
    for w in withdrawals:
        text += f"#{w['id']} {w['first_name']} - {w['prize_name']} (⭐{w['prize_value']})\n"
        kb.append([types.InlineKeyboardButton(text=f"#{w['id']} {w['prize_name']}", 
                                               callback_data=f"wdr_view_{w['id']}")])
    
    kb.append([types.InlineKeyboardButton(text="◀️ Назад", callback_data="admin_withdrawals")])
    await cb.message.edit_text(text, reply_markup=types.InlineKeyboardMarkup(inline_keyboard=kb), parse_mode="HTML")

@admin_router.callback_query(F.data.startswith("wdr_view_"))
async def withdrawal_view(cb: types.CallbackQuery):
    if not is_admin(cb.from_user.id): return
    
    wdr_id = int(cb.data.split("_")[2])
    
    conn = get_db(); cur = conn.cursor(cursor_factory=RealDictCursor)
    cur.execute("""
        SELECT w.*, u.first_name, u.username
        FROM withdrawal_requests w
        JOIN users u ON w.user_id = u.telegram_id::bigint
        WHERE w.id = %s
    """, (wdr_id,))
    w = cur.fetchone(); conn.close()
    
    status_map = {'pending': '⏳ Ожидает', 'processing': '🔄 В обработке', 
                  'completed': '✅ Выполнено', 'rejected': '❌ Отклонено'}
    
    text = f"💳 <b>ЗАЯВКА #{w['id']}</b>\n\n"
    text += f"Пользователь: {w['first_name']} (@{w.get('username', 'нет')})\n"
    text += f"ID: {w['user_id']}\n"
    text += f"Приз: {w['prize_name']}\n"
    text += f"Цена: ⭐ {w['prize_value']}\n"
    text += f"Статус: {status_map.get(w['status'], w['status'])}\n"
    text += f"Дата: {w['created_at'].strftime('%d.%m.%Y %H:%M')}\n"
    
    if w.get('admin_comment'):
        text += f"\n💬 Комментарий: {w['admin_comment']}\n"
    
    kb = []
    if w['status'] == 'pending':
        kb.append([types.InlineKeyboardButton(text="✅ Одобрить", callback_data=f"wdr_approve_{wdr_id}"),
                   types.InlineKeyboardButton(text="❌ Отклонить", callback_data=f"wdr_reject_{wdr_id}")])
    
    kb.append([types.InlineKeyboardButton(text="◀️ Назад", callback_data=f"wdr_list_{w['status']}")])
    await cb.message.edit_text(text, reply_markup=types.InlineKeyboardMarkup(inline_keyboard=kb), parse_mode="HTML")

@admin_router.callback_query(F.data.startswith("wdr_approve_"))
async def withdrawal_approve(cb: types.CallbackQuery):
    if not is_admin(cb.from_user.id): return
    
    wdr_id = int(cb.data.split("_")[2])
    
    conn = get_db(); cur = conn.cursor()
    cur.execute("""
        UPDATE withdrawal_requests 
        SET status = 'completed', admin_id = %s, completed_at = NOW()
        WHERE id = %s
    """, (cb.from_user.id, wdr_id))
    conn.commit(); conn.close()
    
    log_action(cb.from_user.id, 'approve_withdrawal', 'withdrawal', wdr_id)
    await cb.answer("✅ Одобрено")
    await withdrawal_view(cb)

@admin_router.callback_query(F.data.startswith("wdr_reject_"))
async def withdrawal_reject(cb: types.CallbackQuery):
    if not is_admin(cb.from_user.id): return
    
    wdr_id = int(cb.data.split("_")[2])
    
    conn = get_db(); cur = conn.cursor()
    cur.execute("""
        UPDATE withdrawal_requests 
        SET status = 'rejected', admin_id = %s
        WHERE id = %s
    """, (cb.from_user.id, wdr_id))
    conn.commit(); conn.close()
    
    log_action(cb.from_user.id, 'reject_withdrawal', 'withdrawal', wdr_id)
    await cb.answer("❌ Отклонено")
    await withdrawal_view(cb)

# ===== СТАТИСТИКА =====
@admin_router.callback_query(F.data == "admin_stats")
async def stats_menu(cb: types.CallbackQuery):
    if not is_admin(cb.from_user.id): return
    
    conn = get_db(); cur = conn.cursor(cursor_factory=RealDictCursor)
    cur.execute("SELECT * FROM admin_stats_summary")
    stats = cur.fetchone()
    conn.close()
    
    text = f"📊 <b>СТАТИСТИКА</b>\n\n"
    text += f"👥 Пользователей: {stats['total_users']}\n"
    text += f"   За 24ч: +{stats['new_users_24h']}\n"
    text += f"   За 7д: +{stats['new_users_7d']}\n\n"
    text += f"🎮 Игры:\n"
    text += f"   Слоты: {stats['active_slots']}\n"
    text += f"   Рулетки: {stats['active_roulettes']}\n\n"
    text += f"💳 Выводы:\n"
    text += f"   Ожидают: {stats['pending_withdrawals']}\n"
    text += f"   Выполнено: {stats['completed_withdrawals']}\n\n"
    text += f"⭐ Звёзд в системе: {stats['total_stars_in_system']}\n"
    text += f"🚫 Забанено: {stats['banned_users']}\n"
    
    kb = types.InlineKeyboardMarkup(inline_keyboard=[
        [types.InlineKeyboardButton(text="◀️ Назад", callback_data="admin_back")]
    ])
    
    await cb.message.edit_text(text, reply_markup=kb, parse_mode="HTML")

# ===== РУЛЕТКИ =====
@admin_router.callback_query(F.data == "admin_roulettes")
async def roulettes_menu(cb: types.CallbackQuery):
    if not is_admin(cb.from_user.id): return
    
    conn = get_db(); cur = conn.cursor()
    cur.execute("SELECT COUNT(*) FROM roulettes WHERE is_active = true")
    active = cur.fetchone()[0]
    cur.execute("SELECT COUNT(*) FROM roulettes")
    total = cur.fetchone()[0]
    conn.close()
    
    kb = types.InlineKeyboardMarkup(inline_keyboard=[
        [types.InlineKeyboardButton(text="➕ Добавить", callback_data="roulette_add"),
         types.InlineKeyboardButton(text="📋 Список", callback_data="roulette_list")],
        [types.InlineKeyboardButton(text="🎁 Призы", callback_data="roulette_prizes"),
         types.InlineKeyboardButton(text="◀️ Назад", callback_data="admin_back")]
    ])
    await cb.message.edit_text(f"🎡 <b>РУЛЕТКИ</b>\n\nАктивных: {active}\nВсего: {total}", 
                               reply_markup=kb, parse_mode="HTML")

@admin_router.callback_query(F.data == "roulette_add")
async def roulette_add_start(cb: types.CallbackQuery, state: FSMContext):
    if not is_admin(cb.from_user.id): return
    await cb.message.edit_text("Введите название рулетки:\n\n💡 /cancel - отмена")
    await state.set_state(RouletteStates.name)

@admin_router.message(RouletteStates.name)
async def roulette_add_name(msg: types.Message, state: FSMContext):
    await state.update_data(name=msg.text)
    await msg.answer("Введите иконку рулетки (эмодзи):")
    await state.set_state(RouletteStates.icon)

@admin_router.message(RouletteStates.icon)
async def roulette_add_icon(msg: types.Message, state: FSMContext):
    await state.update_data(icon=msg.text)
    await msg.answer("Введите цену в звёздах:")
    await state.set_state(RouletteStates.cost)

@admin_router.message(RouletteStates.cost)
async def roulette_add_cost(msg: types.Message, state: FSMContext):
    try:
        cost = int(msg.text)
        await state.update_data(cost=cost)
        
        kb = types.InlineKeyboardMarkup(inline_keyboard=[
            [types.InlineKeyboardButton(text="💎 Premium", callback_data="rcat_premium"),
             types.InlineKeyboardButton(text="🛒 Normis", callback_data="rcat_normis")],
            [types.InlineKeyboardButton(text="🍟 Бомжик", callback_data="rcat_lowcost"),
             types.InlineKeyboardButton(text="🎁 Бесплатный", callback_data="rcat_free")]
        ])
        await msg.answer("Выберите категорию рулетки:", reply_markup=kb)
        await state.set_state(RouletteStates.category)
    except ValueError:
        await msg.answer("❌ Введите число")

@admin_router.callback_query(RouletteStates.category, F.data.startswith("rcat_"))
async def roulette_add_category(cb: types.CallbackQuery, state: FSMContext):
    try:
        category = cb.data.split("_")[1]
        data = await state.get_data()
        
        name = data.get('name')
        icon = data.get('icon', '🎡')
        cost = data.get('cost')
        
        conn = get_db(); cur = conn.cursor()
        cur.execute("""
            INSERT INTO roulettes (name, icon, cost, category, is_active)
            VALUES (%s, %s, %s, %s, true) RETURNING id
        """, (name, icon, cost, category))
        roulette_id = cur.fetchone()[0]
        conn.commit(); conn.close()
        
        log_action(cb.from_user.id, 'create_roulette', 'roulette', roulette_id, {**data, 'category': category})
        await cb.message.edit_text(f"✅ Рулетка создана!\n\n{icon} {name}\nКатегория: {category}\n⭐ {cost}\nID: {roulette_id}")
        await state.clear()
    except Exception as e:
        await cb.message.edit_text(f"❌ Ошибка: {e}")

@admin_router.callback_query(F.data == "roulette_list")
async def roulette_list(cb: types.CallbackQuery):
    if not is_admin(cb.from_user.id): return
    
    conn = get_db(); cur = conn.cursor(cursor_factory=RealDictCursor)
    cur.execute("SELECT * FROM roulettes ORDER BY id DESC LIMIT 20")
    roulettes = cur.fetchall(); conn.close()
    
    if not roulettes:
        await cb.answer("Рулеток пока нет", show_alert=True)
        return
    
    text = "🎡 <b>СПИСОК РУЛЕТОК</b>\n\n"
    buttons = []
    for r in roulettes:
        status = "✅" if r['is_active'] else "❌"
        text += f"{status} <b>{r['name']}</b>\n"
        text += f"   ID: {r['id']} | Цена: {r['cost']}⭐\n\n"
        buttons.append([
            types.InlineKeyboardButton(text=f"{r['icon']} {r['name']}", callback_data=f"roulette_view_{r['id']}")
        ])
    
    buttons.append([types.InlineKeyboardButton(text="◀️ Назад", callback_data="admin_roulettes")])
    kb = types.InlineKeyboardMarkup(inline_keyboard=buttons)
    await cb.message.edit_text(text, reply_markup=kb, parse_mode="HTML")

@admin_router.callback_query(F.data.startswith("roulette_view_"))
async def roulette_view(cb: types.CallbackQuery):
    if not is_admin(cb.from_user.id): return
    
    roulette_id = int(cb.data.split("_")[2])
    conn = get_db(); cur = conn.cursor(cursor_factory=RealDictCursor)
    cur.execute("SELECT * FROM roulettes WHERE id = %s", (roulette_id,))
    r = cur.fetchone(); conn.close()
    
    if not r:
        await cb.answer("Рулетка не найдена", show_alert=True)
        return
    
    status = "✅ Активна" if r['is_active'] else "❌ Неактивна"
    text = f"🎡 <b>{r['name']}</b>\n\n"
    text += f"ID: {r['id']}\n"
    text += f"Иконка: {r['icon']}\n"
    text += f"Цена: {r['cost']}⭐\n"
    text += f"Категория: {r.get('category', 'normis')}\n"
    text += f"Статус: {status}\n"
    
    kb = types.InlineKeyboardMarkup(inline_keyboard=[
        [types.InlineKeyboardButton(text="🔄 Вкл/Выкл", callback_data=f"roulette_toggle_{roulette_id}")],
        [types.InlineKeyboardButton(text="📂 Категория", callback_data=f"roulette_edit_cat_{roulette_id}")],
        [types.InlineKeyboardButton(text="🗑 Удалить", callback_data=f"roulette_delete_{roulette_id}"),
         types.InlineKeyboardButton(text="◀️ Назад", callback_data="roulette_list")]
    ])
    await cb.message.edit_text(text, reply_markup=kb, parse_mode="HTML")

@admin_router.callback_query(F.data.startswith("roulette_edit_cat_"))
async def roulette_edit_category(cb: types.CallbackQuery, state: FSMContext):
    roulette_id = int(cb.data.split("_")[3])
    await state.update_data(edit_id=roulette_id)
    
    kb = types.InlineKeyboardMarkup(inline_keyboard=[
        [types.InlineKeyboardButton(text="💎 Premium", callback_data="rcatset_premium"),
         types.InlineKeyboardButton(text="🛒 Normis", callback_data="rcatset_normis")],
        [types.InlineKeyboardButton(text="🍟 Бомжик", callback_data="rcatset_lowcost"),
         types.InlineKeyboardButton(text="🎁 Бесплатный", callback_data="rcatset_free")],
        [types.InlineKeyboardButton(text="◀️ Назад", callback_data=f"roulette_view_{roulette_id}")]
    ])
    await cb.message.edit_text("Выберите новую категорию рулетки:", reply_markup=kb)

@admin_router.callback_query(F.data.startswith("rcatset_"))
async def roulette_edit_category_save(cb: types.CallbackQuery, state: FSMContext):
    category = cb.data.split("_")[1]
    data = await state.get_data()
    roulette_id = data['edit_id']
    
    try:
        conn = get_db(); cur = conn.cursor()
        cur.execute("UPDATE roulettes SET category = %s WHERE id = %s", (category, roulette_id))
        conn.commit(); conn.close()
        
        log_action(cb.from_user.id, 'edit_roulette', 'roulette', roulette_id, {'category': category})
        await cb.message.edit_text(f"✅ Категория рулетки обновлена на: {category}")
    except Exception as e:
        await cb.message.edit_text(f"❌ Ошибка: {e}")
    
    await state.clear()

@admin_router.callback_query(F.data.startswith("roulette_toggle_"))
async def roulette_toggle(cb: types.CallbackQuery):
    if not is_admin(cb.from_user.id): return
    
    roulette_id = int(cb.data.split("_")[2])
    conn = get_db(); cur = conn.cursor()
    cur.execute("UPDATE roulettes SET is_active = NOT is_active WHERE id = %s RETURNING is_active", (roulette_id,))
    new_status = cur.fetchone()[0]
    conn.commit(); conn.close()
    
    log_action(cb.from_user.id, 'toggle_roulette', 'roulette', roulette_id, {'is_active': new_status})
    await cb.answer(f"✅ Рулетка {'включена' if new_status else 'выключена'}")
    await roulette_view(cb)

@admin_router.callback_query(F.data.startswith("roulette_delete_"))
async def roulette_delete(cb: types.CallbackQuery):
    if not is_admin(cb.from_user.id): return
    
    roulette_id = int(cb.data.split("_")[2])
    conn = get_db(); cur = conn.cursor()
    cur.execute("DELETE FROM roulettes WHERE id = %s", (roulette_id,))
    conn.commit(); conn.close()
    
    log_action(cb.from_user.id, 'delete_roulette', 'roulette', roulette_id, {})
    await cb.answer("✅ Рулетка удалена")
    await roulettes_menu(cb)

@admin_router.callback_query(F.data == "roulette_prizes")
async def roulette_prizes_menu(cb: types.CallbackQuery):
    if not is_admin(cb.from_user.id): return
    
    text = "🎁 <b>ПРИЗЫ РУЛЕТОК</b>\n\nВыберите действие:"
    kb = types.InlineKeyboardMarkup(inline_keyboard=[
        [types.InlineKeyboardButton(text="➕ Добавить приз", callback_data="prize_add_roulette")],
        [types.InlineKeyboardButton(text="📋 Список призов", callback_data="prize_list_roulette")],
        [types.InlineKeyboardButton(text="◀️ Назад", callback_data="admin_roulettes")]
    ])
    await cb.message.edit_text(text, reply_markup=kb, parse_mode="HTML")

@admin_router.callback_query(F.data == "prize_add_roulette")
async def prize_add_roulette_start(cb: types.CallbackQuery):
    if not is_admin(cb.from_user.id): return
    
    text = "Выберите способ добавления приза:"
    kb = types.InlineKeyboardMarkup(inline_keyboard=[
        [types.InlineKeyboardButton(text="➕ Добавить вручную", callback_data="prize_add_manual_roulette")],
        [types.InlineKeyboardButton(text="🔗 Из Fragment", callback_data="prize_add_link_roulette")],
        [types.InlineKeyboardButton(text="◀️ Назад", callback_data="roulette_prizes")]
    ])
    await cb.message.edit_text(text, reply_markup=kb, parse_mode="HTML")

@admin_router.callback_query(F.data == "prize_add_manual_roulette")
async def prize_add_manual_roulette_start(cb: types.CallbackQuery, state: FSMContext):
    if not is_admin(cb.from_user.id): return
    
    await state.update_data(prize_type='roulette', add_method='manual')
    conn = get_db(); cur = conn.cursor(cursor_factory=RealDictCursor)
    cur.execute("SELECT id, name, icon FROM roulettes ORDER BY id DESC")
    roulettes = cur.fetchall(); conn.close()
    
    if not roulettes:
        await cb.answer("Сначала создайте рулетку", show_alert=True)
        return
    
    kb = [[types.InlineKeyboardButton(text=f"{r['icon']} {r['name']}", callback_data=f"prizemanual_roulette_{r['id']}")] for r in roulettes]
    kb.append([types.InlineKeyboardButton(text="◀️ Отмена", callback_data="roulette_prizes")])
    
    await cb.message.edit_text("Выберите рулетку для добавления приза:", reply_markup=types.InlineKeyboardMarkup(inline_keyboard=kb))

@admin_router.callback_query(F.data == "prize_add_link_roulette")
async def prize_add_link_roulette_start(cb: types.CallbackQuery, state: FSMContext):
    if not is_admin(cb.from_user.id): return
    
    # Показываем список рулеток
    conn = get_db(); cur = conn.cursor(cursor_factory=RealDictCursor)
    cur.execute("SELECT id, name, icon FROM roulettes ORDER BY id DESC")
    roulettes = cur.fetchall(); conn.close()
    
    if not roulettes:
        await cb.answer("Сначала создайте рулетку", show_alert=True)
        return
    
    text = "Выберите рулетку для добавления приза:"
    kb = [[types.InlineKeyboardButton(text=f"{r['icon']} {r['name']}", callback_data=f"prizelink_roulette_{r['id']}")] for r in roulettes]
    kb.append([types.InlineKeyboardButton(text="◀️ Отмена", callback_data="roulette_prizes")])
    await cb.message.edit_text(text, reply_markup=types.InlineKeyboardMarkup(inline_keyboard=kb), parse_mode="HTML")

@admin_router.callback_query(F.data.startswith("prizelink_roulette_"))
async def prize_link_select_roulette(cb: types.CallbackQuery, state: FSMContext):
    if not is_admin(cb.from_user.id): return
    
    roulette_id = int(cb.data.split("_")[2])
    await state.update_data(prize_type='roulette', game_id=roulette_id)
    await cb.message.edit_text("Введите ссылку на NFT с Fragment.com:")
    await state.set_state(PrizeStates.link)

@admin_router.callback_query(F.data == "prize_list_roulette")
async def prize_list_roulette(cb: types.CallbackQuery):
    if not is_admin(cb.from_user.id): return
    
    conn = get_db(); cur = conn.cursor(cursor_factory=RealDictCursor)
    cur.execute("""
        SELECT rp.*, r.name as roulette_name
        FROM roulette_prizes rp
        JOIN roulettes r ON rp.roulette_id = r.id
        ORDER BY rp.id DESC LIMIT 20
    """)
    prizes = cur.fetchall(); conn.close()
    
    if not prizes:
        await cb.answer("Призов пока нет", show_alert=True)
        return
    
    text = "🎁 <b>ПРИЗЫ РУЛЕТОК</b>\n\n"
    kb = []
    
    for p in prizes:
        qty_text = f"({p['quantity']})" if p['quantity'] >= 0 else ""
        text += f"{p['icon']} <b>{p['name']}</b> {qty_text} - ⭐{p['value']} | {p['probability']}%\n"
        kb.append([types.InlineKeyboardButton(text=f"{p['icon']} {p['name']}", callback_data=f"prize_view_roulette_{p['id']}")])
    
    kb.extend([
        [types.InlineKeyboardButton(text="➕ Добавить приз", callback_data="prize_add_roulette")],
        [types.InlineKeyboardButton(text="◀️ Назад", callback_data="roulette_prizes")]
    ])
    
    await cb.message.edit_text(text, reply_markup=types.InlineKeyboardMarkup(inline_keyboard=kb), parse_mode="HTML")

@admin_router.callback_query(F.data.startswith("prize_add_manual_egg_"))
async def prize_add_manual_egg_start(cb: types.CallbackQuery, state: FSMContext):
    if not is_admin(cb.from_user.id): return
    
    egg_id = int(cb.data.split("_")[4])
    await state.update_data(prize_type='egg', add_method='manual', game_id=egg_id)
    await cb.message.edit_text("Введите название приза:")
    await state.set_state(PrizeStates.name)

@admin_router.callback_query(F.data.startswith("prize_add_nft_egg_"))
async def prize_add_nft_egg_start(cb: types.CallbackQuery, state: FSMContext):
    if not is_admin(cb.from_user.id): return
    
    egg_id = int(cb.data.split("_")[4])
    await state.update_data(prize_type='egg', game_id=egg_id)
    await cb.message.edit_text("Отправьте ссылку на NFT с Fragment.com:")
    await state.set_state(PrizeStates.link)

# ===== ЯЙЦА =====
@admin_router.callback_query(F.data == "admin_eggs")
async def admin_eggs_menu(cb: types.CallbackQuery):
    if not is_admin(cb.from_user.id): return
    
    kb = types.InlineKeyboardMarkup(inline_keyboard=[
        [types.InlineKeyboardButton(text="➕ Добавить яйцо", callback_data="egg_add")],
        [types.InlineKeyboardButton(text="📋 Список яиц", callback_data="egg_list")],
        [types.InlineKeyboardButton(text="🔙 Назад", callback_data="admin_back")]
    ])
    await cb.message.edit_text("🥚 <b>УПРАВЛЕНИЕ ЯЙЦАМИ</b>", reply_markup=kb, parse_mode="HTML")

@admin_router.callback_query(F.data == "egg_add")
async def egg_add_start(cb: types.CallbackQuery, state: FSMContext):
    if not is_admin(cb.from_user.id): return
    await cb.message.edit_text("Введите название яйца:\n\n💡 /cancel - отмена")
    await state.set_state(EggStates.name)

@admin_router.message(EggStates.name)
async def egg_add_name(msg: types.Message, state: FSMContext):
    await state.update_data(name=msg.text)
    await msg.answer("Введите иконку яйца (эмодзи):")
    await state.set_state(EggStates.icon)

@admin_router.message(EggStates.icon)
async def egg_add_icon(msg: types.Message, state: FSMContext):
    await state.update_data(icon=msg.text)
    await msg.answer("Введите цену в звёздах:")
    await state.set_state(EggStates.cost)

@admin_router.message(EggStates.cost)
async def egg_add_cost(msg: types.Message, state: FSMContext):
    try:
        cost = int(msg.text)
        await state.update_data(cost=cost)
        
        kb = types.InlineKeyboardMarkup(inline_keyboard=[
            [types.InlineKeyboardButton(text="💎 Premium", callback_data="ecat_premium"),
             types.InlineKeyboardButton(text="🛒 Normis", callback_data="ecat_normis")],
            [types.InlineKeyboardButton(text="🍟 Бомжик", callback_data="ecat_lowcost"),
             types.InlineKeyboardButton(text="🎁 Бесплатный", callback_data="ecat_free")]
        ])
        await msg.answer("Выберите категорию яйца:", reply_markup=kb)
        await state.set_state(EggStates.category)
    except ValueError:
        await msg.answer("❌ Введите число")

@admin_router.callback_query(EggStates.category, F.data.startswith("ecat_"))
async def egg_add_category(cb: types.CallbackQuery, state: FSMContext):
    try:
        category = cb.data.split("_")[1]
        data = await state.get_data()
        
        name = data.get('name')
        icon = data.get('icon', '🥚')
        cost = data.get('cost')
        
        conn = get_db(); cur = conn.cursor()
        cur.execute("""
            INSERT INTO eggs (name, icon, cost, category, is_active)
            VALUES (%s, %s, %s, %s, true) RETURNING id
        """, (name, icon, cost, category))
        egg_id = cur.fetchone()[0]
        conn.commit(); conn.close()
        
        log_action(cb.from_user.id, 'create_egg', 'egg', egg_id, {**data, 'category': category})
        
        kb = [
            [types.InlineKeyboardButton(text="🎁 Добавить призы", callback_data=f"egg_add_prize_{egg_id}")],
            [types.InlineKeyboardButton(text="📋 К списку яиц", callback_data="egg_list")]
        ]
        
        await cb.message.edit_text(
            f"✅ Яйцо создано!\n\n{icon} {name}\nКатегория: {category}\n⭐ {cost}\nID: {egg_id}",
            reply_markup=types.InlineKeyboardMarkup(inline_keyboard=kb)
        )
        await state.clear()
    except Exception as e:
        await cb.message.edit_text(f"❌ Ошибка: {e}")

@admin_router.callback_query(F.data == "egg_list")
async def egg_list(cb: types.CallbackQuery):
    if not is_admin(cb.from_user.id): return
    
    conn = get_db(); cur = conn.cursor(cursor_factory=RealDictCursor)
    cur.execute("SELECT * FROM eggs ORDER BY id DESC LIMIT 20")
    eggs = cur.fetchall(); conn.close()
    
    if not eggs:
        kb = [[types.InlineKeyboardButton(text="➕ Добавить яйцо", callback_data="egg_add")],
              [types.InlineKeyboardButton(text="🔙 Назад", callback_data="admin_eggs")]]
        await cb.message.edit_text("Яиц пока нет", reply_markup=types.InlineKeyboardMarkup(inline_keyboard=kb))
        return
    
    text = "🥚 <b>СПИСОК ЯИЦ</b>\n\n"
    kb = []
    for e in eggs:
        status = "✅" if e['is_active'] else "❌"
        text += f"{status} {e['icon']} {e['name']} - {e['cost']}⭐ (ID: {e['id']})\n"
        kb.append([types.InlineKeyboardButton(text=f"{e['icon']} {e['name']}", callback_data=f"egg_view_{e['id']}")])
    
    kb.append([types.InlineKeyboardButton(text="🔙 Назад", callback_data="admin_eggs")])
    await cb.message.edit_text(text, reply_markup=types.InlineKeyboardMarkup(inline_keyboard=kb), parse_mode="HTML")

@admin_router.callback_query(F.data.startswith("egg_view_"))
async def egg_view(cb: types.CallbackQuery):
    if not is_admin(cb.from_user.id): return
    
    egg_id = int(cb.data.split("_")[2])
    conn = get_db(); cur = conn.cursor(cursor_factory=RealDictCursor)
    cur.execute("SELECT * FROM eggs WHERE id = %s", (egg_id,))
    e = cur.fetchone()
    
    if not e:
        await cb.answer("Яйцо не найдено"); return
    
    cur.execute("SELECT COUNT(*) as cnt FROM egg_prizes WHERE egg_id = %s", (egg_id,))
    prizes_count = cur.fetchone()['cnt']
    conn.close()
    
    status = "Активно" if e['is_active'] else "Неактивно"
    text = f"""
🥚 <b>{e['name']}</b>

{e['icon']} Иконка: {e['icon']}
⭐ Цена: {e['cost']}
📂 Категория: {e.get('category', 'normis')}
🎁 Призов: {prizes_count}
📊 Статус: {status}
🆔 ID: {e['id']}
"""
    
    kb = [
        [types.InlineKeyboardButton(text="🎁 Призы", callback_data=f"egg_prizes_{egg_id}"),
         types.InlineKeyboardButton(text="✏️ Редактировать", callback_data=f"egg_edit_{egg_id}")],
        [types.InlineKeyboardButton(text="🔄 Вкл/Выкл", callback_data=f"egg_toggle_{egg_id}"),
         types.InlineKeyboardButton(text="🗑 Удалить", callback_data=f"egg_delete_{egg_id}")],
        [types.InlineKeyboardButton(text="🔙 К списку", callback_data="egg_list")]
    ]
    
    await cb.message.edit_text(text, reply_markup=types.InlineKeyboardMarkup(inline_keyboard=kb), parse_mode="HTML")

@admin_router.callback_query(F.data.startswith("egg_toggle_"))
async def egg_toggle(cb: types.CallbackQuery):
    if not is_admin(cb.from_user.id): return
    
    egg_id = int(cb.data.split("_")[2])
    conn = get_db(); cur = conn.cursor()
    cur.execute("UPDATE eggs SET is_active = NOT is_active WHERE id = %s RETURNING is_active", (egg_id,))
    new_status = cur.fetchone()[0]
    conn.commit(); conn.close()
    
    log_action(cb.from_user.id, 'toggle_egg', 'egg', egg_id, {'is_active': new_status})
    await cb.answer(f"✅ Яйцо {'активировано' if new_status else 'деактивировано'}")
    await egg_view(cb)

@admin_router.callback_query(F.data.startswith("egg_delete_"))
async def egg_delete(cb: types.CallbackQuery):
    if not is_admin(cb.from_user.id): return
    
    egg_id = int(cb.data.split("_")[2])
    conn = get_db(); cur = conn.cursor()
    cur.execute("DELETE FROM eggs WHERE id = %s", (egg_id,))
    conn.commit(); conn.close()
    
    log_action(cb.from_user.id, 'delete_egg', 'egg', egg_id, {})
    await cb.answer("✅ Яйцо удалено")
    await egg_list(cb)

@admin_router.callback_query(F.data.startswith("egg_prizes_"))
async def egg_prizes(cb: types.CallbackQuery):
    if not is_admin(cb.from_user.id): return
    
    egg_id = int(cb.data.split("_")[2])
    
    conn = get_db(); cur = conn.cursor(cursor_factory=RealDictCursor)
    cur.execute("SELECT * FROM eggs WHERE id = %s", (egg_id,))
    egg = cur.fetchone()
    
    if not egg:
        await cb.answer("Яйцо не найдено"); return
    
    cur.execute("SELECT * FROM egg_prizes WHERE egg_id = %s ORDER BY id", (egg_id,))
    prizes = cur.fetchall(); conn.close()
    
    text = f"🥚 <b>{egg['name']}</b> - Призы\n\n"
    kb = []
    
    if prizes:
        for p in prizes:
            qty_text = f" (x{p['quantity']})" if p.get('quantity') and p['quantity'] != -1 else ""
            text += f"• {p['icon']} {p['name']} - {p['value']}⭐ ({p['probability']}%){qty_text}\n"
            kb.append([types.InlineKeyboardButton(text=f"{p['icon']} {p['name']}", callback_data=f"prize_view_egg_{p['id']}")])
    else:
        text += "Призов пока нет\n"
    
    kb.extend([
        [types.InlineKeyboardButton(text="➕ Добавить приз вручную", callback_data=f"prize_add_manual_egg_{egg_id}"),
         types.InlineKeyboardButton(text="🔗 Добавить NFT", callback_data=f"prize_add_nft_egg_{egg_id}")],
        [types.InlineKeyboardButton(text="🔙 Назад", callback_data=f"egg_view_{egg_id}")]
    ])
    
    await cb.message.edit_text(text, reply_markup=types.InlineKeyboardMarkup(inline_keyboard=kb), parse_mode="HTML")

@admin_router.callback_query(F.data.startswith("egg_edit_"))
async def egg_edit_menu(cb: types.CallbackQuery, state: FSMContext):
    egg_id = int(cb.data.split("_")[2])
    await state.update_data(edit_id=egg_id)
    
    kb = types.InlineKeyboardMarkup(inline_keyboard=[
        [types.InlineKeyboardButton(text="📝 Название", callback_data=f"egg_edit_field_name_{egg_id}"),
         types.InlineKeyboardButton(text="🎨 Иконка", callback_data=f"egg_edit_field_icon_{egg_id}")],
        [types.InlineKeyboardButton(text="⭐ Цена", callback_data=f"egg_edit_field_cost_{egg_id}"),
         types.InlineKeyboardButton(text="📂 Категория", callback_data=f"egg_edit_field_cat_{egg_id}")],
        [types.InlineKeyboardButton(text="🔙 Назад", callback_data=f"egg_view_{egg_id}")]
    ])
    await cb.message.edit_text("Что редактируем в яйце?", reply_markup=kb)

# Обработка выбора поля для редактирования
@admin_router.callback_query(F.data.startswith("egg_edit_field_"))
async def egg_edit_field_selected(cb: types.CallbackQuery, state: FSMContext):
    if not is_admin(cb.from_user.id): return
    
    parts = cb.data.split("_")
    field = parts[3]
    egg_id = int(parts[4])
    
    if field == 'cat':
        kb = types.InlineKeyboardMarkup(inline_keyboard=[
            [types.InlineKeyboardButton(text="💎 Premium", callback_data="ecatset_premium"),
             types.InlineKeyboardButton(text="🛒 Normis", callback_data="ecatset_normis")],
            [types.InlineKeyboardButton(text="🍟 Бомжик", callback_data="ecatset_lowcost"),
             types.InlineKeyboardButton(text="🎁 Бесплатный", callback_data="ecatset_free")],
            [types.InlineKeyboardButton(text="◀️ Назад", callback_data=f"egg_edit_{egg_id}")]
        ])
        await cb.message.edit_text("Выберите новую категорию яйца:", reply_markup=kb)
        return

    fields = {"name": "название", "icon": "иконку (эмодзи)", "cost": "цену (число)"}
    
    await state.update_data(edit_id=egg_id, edit_field=field)
    await cb.message.edit_text(f"Введите новое {fields[field]}:")
    await state.set_state(EggStates.edit_value)

@admin_router.callback_query(F.data.startswith("ecatset_"))
async def egg_edit_category_save(cb: types.CallbackQuery, state: FSMContext):
    category = cb.data.split("_")[1]
    data = await state.get_data()
    egg_id = data['edit_id']
    
    try:
        conn = get_db(); cur = conn.cursor()
        cur.execute("UPDATE eggs SET category = %s WHERE id = %s", (category, egg_id))
        conn.commit(); conn.close()
        
        log_action(cb.from_user.id, 'edit_egg', 'egg', egg_id, {'category': category})
        await cb.message.edit_text(f"✅ Категория яйца обновлена на: {category}")
    except Exception as e:
        await cb.message.edit_text(f"❌ Ошибка: {e}")
    
    await state.clear()

@admin_router.message(EggStates.edit_value)
async def egg_edit_value_save(msg: types.Message, state: FSMContext):
    data = await state.get_data()
    egg_id = data['edit_id']
    field = data['edit_field']
    val = msg.text
    
    try:
        conn = get_db(); cur = conn.cursor()
        if field == 'cost':
            cur.execute(f"UPDATE eggs SET {field} = %s WHERE id = %s", (int(val), egg_id))
        else:
            cur.execute(f"UPDATE eggs SET {field} = %s WHERE id = %s", (val, egg_id))
        conn.commit(); conn.close()
        
        await msg.answer(f"✅ Изменено!")
        await state.clear()
        # Возвращаемся в просмотр яйца (создаем фейковый callback)
        cb = types.CallbackQuery(id="0", from_user=msg.from_user, chat_instance="0", message=msg, data=f"egg_view_{egg_id}")
        await egg_view(cb)
    except Exception as e:
        await msg.answer(f"❌ Ошибка: {e}")

# ===== НАЗАД =====
@admin_router.callback_query(F.data == "admin_back")
async def admin_back(cb: types.CallbackQuery, state: FSMContext = None):
    if not is_admin(cb.from_user.id): return
    if state: await state.clear()
    
    kb = types.InlineKeyboardMarkup(inline_keyboard=[
        [types.InlineKeyboardButton(text="🎰 Слоты", callback_data="admin_slots"),
         types.InlineKeyboardButton(text="🎡 Рулетки", callback_data="admin_roulettes")],
        [types.InlineKeyboardButton(text="🥚 Яйца", callback_data="admin_eggs"),
         types.InlineKeyboardButton(text="📦 Запасы", callback_data="admin_inventory")],
        [types.InlineKeyboardButton(text="👥 Пользователи", callback_data="admin_users"),
         types.InlineKeyboardButton(text="💳 Выводы", callback_data="admin_withdrawals")],
        [types.InlineKeyboardButton(text="📊 Статистика", callback_data="admin_stats")]
    ])
    await cb.message.edit_text("🎮 <b>АДМИН ПАНЕЛЬ</b>", reply_markup=kb, parse_mode="HTML")
