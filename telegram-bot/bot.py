#!/usr/bin/env python3
"""
Telegram Bot для Rich Bot Casino
Чистая версия без дублирующих обработчиков
"""

import asyncio
import os
import logging
import aiohttp
from urllib.parse import urlencode

# Настройка логирования
logging.basicConfig(
    level=logging.DEBUG,  # DEBUG вместо INFO
    format='%(asctime)s - %(name)s - %(levelname)s - %(message)s',
    force=True
)
logger = logging.getLogger(__name__)

from aiogram import Bot, Dispatcher, F, Router
from aiogram.filters import Command, CommandStart
from aiogram.fsm.context import FSMContext
from aiogram.types import (
    Message,
    InlineKeyboardMarkup,
    InlineKeyboardButton,
    WebAppInfo,
    MenuButtonWebApp,
    BotCommand,
    BotCommandScopeDefault,
    PreCheckoutQuery
)
from aiogram.enums import ParseMode
from aiogram.client.default import DefaultBotProperties

# Импорт админ панели
from admin import admin_router

# ===== КОНФИГУРАЦИЯ =====
BOT_TOKEN = os.getenv('TELEGRAM_BOT_TOKEN')
WEBAPP_URL = os.getenv('WEBAPP_URL', 'https://rich-bot.ru')
# Внутренний URL бэкенда для связи между контейнерами
BACKEND_API_URL = os.getenv('BACKEND_API_URL', 'http://backend:3000/api')

if not BOT_TOKEN:
    raise ValueError("TELEGRAM_BOT_TOKEN не установлен в .env!")

# ===== ИНИЦИАЛИЗАЦИЯ =====
bot = Bot(token=BOT_TOKEN, default=DefaultBotProperties(parse_mode=ParseMode.HTML))
dp = Dispatcher()

# ===== ВАЖНО! ПОДКЛЮЧАЕМ РОУТЕРЫ СРАЗУ =====
# Сначала admin_router (более специфичные обработчики)
dp.include_router(admin_router)
logger.info("✅ Admin router подключен")

# Создаем основной роутер для всех команд бота
main_router = Router()

# Потом main_router (fallback обработчики)
# ВАЖНО: подключаем ДО регистрации обработчиков!
dp.include_router(main_router)
logger.info("✅ Main router подключен")


# ===== КЛАВИАТУРЫ =====
def get_webapp_keyboard(referral_code=None):
    """Клавиатура с кнопкой открытия Mini App (логика AstroCompanion)"""
    url = WEBAPP_URL
    if referral_code:
        separator = "&" if "?" in url else "?"
        url = f"{url}{separator}referral_code={referral_code}"
        
    return InlineKeyboardMarkup(inline_keyboard=[[
        InlineKeyboardButton(
            text="🎮 Открыть Rich Bot",
            web_app=WebAppInfo(url=url)
        )
    ]])


# ===== КОМАНДЫ БОТА =====
@main_router.message(CommandStart())
async def cmd_start(message: Message):
    """Обработчик команды /start"""
    user = message.from_user
    referral_code = None
    
    if message.text and len(message.text.split()) > 1:
        referral_code = message.text.split()[1]
        
        # Передаем информацию о реферале на бэкенд (логика адаптирована из AstroCompanion)
        try:
            logger.info(f"🔗 Попытка привязки реферала: tgId={user.id}, code={referral_code}")
            async with aiohttp.ClientSession() as session:
                async with session.post(f"{BACKEND_API_URL}/referrals/pre-link", json={
                    "telegramId": user.id,
                    "referralCode": referral_code,
                    "firstName": user.first_name,
                    "lastName": user.last_name,
                    "username": user.username
                }) as resp:
                    resp_data = await resp.json()
                    if resp.status == 200:
                        logger.info(f"✅ Реферал {user.id} успешно обработан: {resp_data}")
                    else:
                        logger.warning(f"⚠️ Ошибка привязки реферала: {resp.status} - {resp_data}")
        except Exception as e:
            logger.error(f"❌ Ошибка связи с бэкендом при /start: {e}")
    
    welcome_text = f"""
👋 Привет, <b>{user.first_name}</b>!

Добро пожаловать в <b>Rich Bot</b> — твоё казино в Telegram! 🎰

🎮 <b>Что тебя ждёт:</b>
• Слоты, рулетка, апгрейды
• NFT призы с Fragment.com
• Реферальная система
• Ежедневные бонусы

{"🎁 <b>Бонус:</b> Ты пришёл по реферальной ссылке! +100 ⭐" if referral_code else ""}

Нажми кнопку ниже, чтобы начать! 👇
"""
    
    await message.answer(text=welcome_text, reply_markup=get_webapp_keyboard(referral_code))
    logger.info(f"Пользователь {user.id} (@{user.username}) запустил бота. Реферальный код: {referral_code}")


@main_router.message(Command("help"))
async def cmd_help(message: Message):
    """Справка по боту"""
    help_text = """
❓ <b>Помощь по боту Rich Bot</b>

<b>Основные команды:</b>
/start - Запустить и открыть бота
/help - Показать эту справку
/balance - Узнать свой баланс
/referral - Получить реферальную ссылку

📱 <b>Откройте Mini App для игры!</b>
"""
    await message.answer(help_text, reply_markup=get_webapp_keyboard())


@main_router.message(Command("balance"))
async def cmd_balance(message: Message):
    """Показать баланс"""
    # TODO: Интеграция с backend API
    balance_text = """
💰 <b>Твой баланс:</b>

⭐️ Stars: <b>1000</b>
🎟 Билеты: <b>5</b>

<i>Открой приложение для подробной информации</i>
"""
    await message.answer(balance_text, reply_markup=get_webapp_keyboard())


@main_router.message(Command("referral"))
async def cmd_referral(message: Message):
    """Реферальная программа"""
    user = message.from_user
    referral_code = f"ref_{user.id}"
    bot_username = (await bot.get_me()).username
    referral_link = f"https://t.me/{bot_username}?start={referral_code}"
    
    referral_text = f"""
👥 <b>Реферальная программа</b>

Твоя реферальная ссылка:
<code>{referral_link}</code>

💰 <b>Бонусы за рефералов:</b>
• Твой реферал получает: +100 ⭐
• Ты получаешь: +50 ⭐
• + 10% от его выигрышей навсегда!

Приглашай друзей и зарабатывай! 🚀
"""
    await message.answer(referral_text)


# ===== PAYMENT HANDLERS =====
@main_router.pre_checkout_query()
async def process_pre_checkout(pre_checkout_query: PreCheckoutQuery):
    """Обработка pre-checkout запроса"""
    await pre_checkout_query.answer(ok=True)
    logger.info(f"Pre-checkout от {pre_checkout_query.from_user.id}: {pre_checkout_query.invoice_payload}")


@main_router.message(F.content_type == 'successful_payment')
async def process_successful_payment(message: Message):
    """Обработка успешного платежа"""
    try:
        payment = message.successful_payment
        user_id = message.from_user.id
        amount = payment.total_amount # В звездах это целое число
        
        logger.info(f"💰 Успешный платёж от {user_id}: {amount} Stars")
        
        # Уведомляем бэкенд об оплате
        async with aiohttp.ClientSession() as session:
            webhook_secret = os.getenv('TELEGRAM_WEBHOOK_SECRET', 'super_secret_123_qwe')
            async with session.post(
                f"{BACKEND_API_URL}/payment/webhook/telegram",
                json={
                    "user_id": user_id,
                    "amount": amount,
                    "transaction_id": payment.telegram_payment_charge_id,
                    "status": "paid"
                },
                headers={"x-telegram-signature": webhook_secret}
            ) as resp:
                if resp.status == 200:
                    logger.info(f"✅ Бэкенд подтвердил начисление для {user_id}")
                    await message.answer(
                        f"✅ <b>Оплата прошла успешно!</b>\n\n"
                        f"Баланс пополнен на <b>{amount} ⭐</b>\n"
                        f"Приятной игры! 🎰"
                    )
                else:
                    resp_text = await resp.text()
                    logger.error(f"❌ Бэкенд отклонил платеж: {resp.status} - {resp_text}")
                    await message.answer("⚠️ Оплата прошла, но возникла ошибка при зачислении. Пожалуйста, напишите в поддержку.")

    except Exception as e:
        logger.error(f"Ошибка обработки платежа: {e}")
        await message.answer("❌ Ошибка обработки платежа. Обратитесь в поддержку.")


# ===== FALLBACK HANDLER =====
@main_router.message(F.text)
async def handle_text(message: Message, state: FSMContext):
    """
    Обработчик всех текстовых сообщений
    ВАЖНО: Игнорирует команды и FSM состояния
    """
    # Игнорируем команды
    if message.text and message.text.startswith('/'):
        return
    
    # Игнорируем FSM состояния
    current_state = await state.get_state()
    if current_state is not None:
        logger.debug(f"[FSM] Игнорируем текст от {message.from_user.id}, состояние: {current_state}")
        return
    
    # Обычный текст - предлагаем использовать команды
    await message.answer(
        text="Используй команды бота или открой приложение! 🤖",
        reply_markup=get_webapp_keyboard()
    )


# ===== STARTUP/SHUTDOWN =====
async def set_bot_commands(bot: Bot):
    """Установка команд бота и кнопки меню"""
    commands = [
        BotCommand(command="start", description="🤖 Открыть бота"),
        BotCommand(command="help", description="❓ Помощь"),
        BotCommand(command="balance", description="💰 Баланс"),
        BotCommand(command="referral", description="👥 Реферальная программа"),
    ]
    await bot.set_my_commands(commands, scope=BotCommandScopeDefault())
    
    # Кнопка меню с Mini App
    await bot.set_chat_menu_button(
        menu_button=MenuButtonWebApp(
            text="🎮 Открыть Rich Bot",
            web_app=WebAppInfo(url=WEBAPP_URL)
        )
    )
    logger.info("Команды бота и кнопка меню установлены")


async def on_startup(bot: Bot):
    """Действия при запуске бота"""
    await set_bot_commands(bot)
    me = await bot.get_me()
    logger.info(f"Бот запущен: @{me.username}")
    logger.info(f"Mini App URL: {WEBAPP_URL}")


async def on_shutdown(bot: Bot):
    """Действия при остановке бота"""
    logger.info("Бот останавливается...")
    await bot.session.close()


# ===== MAIN =====
async def main():
    """Главная функция"""
    # Регистрация обработчиков startup/shutdown
    dp.startup.register(on_startup)
    dp.shutdown.register(on_shutdown)
    
    # Роутеры уже подключены на уровне модуля!
    
    # Запуск HTTP API сервера для Backend <-> Bot коммуникации
    try:
        from api_server import start_api_server, bot as api_bot
        api_bot.set(bot)
        api_task = asyncio.create_task(start_api_server(host='0.0.0.0', port=8000))
        logger.info("🌐 API Server запущен на http://0.0.0.0:8000")
    except Exception as e:
        logger.warning(f"Failed to start API server: {e}")
    
    # Запуск polling
    logger.info("Запуск бота...")
    try:
        await dp.start_polling(bot, allowed_updates=dp.resolve_used_update_types())
    finally:
        await bot.session.close()


if __name__ == '__main__':
    try:
        asyncio.run(main())
    except (KeyboardInterrupt, SystemExit):
        logger.info("Бот остановлен пользователем")
