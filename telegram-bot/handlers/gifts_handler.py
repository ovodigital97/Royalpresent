"""
Обработчик подарков Telegram Gifts
Автоматическое начисление звёзд при получении подарка
"""

from aiogram import Router, types, F
from aiogram.filters import Command
from database.database import get_user, update_user_balance, log_transaction
import logging

router = Router()
logger = logging.getLogger(__name__)

# Таблица конвертации подарков в звёзды
GIFT_VALUES = {
    # По ID подарка (когда Telegram откроет полное API)
    'delicious_cake': 500,
    'green_star': 1000,
    'blue_star': 2000,
    'red_star': 5000,
    
    # По стоимости подарка в Telegram Stars (fallback)
    '1-50': 500,      # Дешёвые подарки
    '51-200': 2000,   # Средние
    '201-500': 5000,  # Дорогие
    '501+': 10000,    # Очень дорогие
}

@router.message(F.content_type == types.ContentType.GIFT)
async def handle_gift(message: types.Message):
    """
    Автоматическая обработка полученного подарка
    """
    try:
        user_id = message.from_user.id
        user = await get_user(user_id)
        
        if not user:
            await message.answer(
                "❌ Пользователь не найден. Сначала запустите бота: /start"
            )
            return
        
        # Получаем информацию о подарке
        gift = message.gift
        
        # ВАЖНО: На данный момент (декабрь 2024) Telegram не предоставляет
        # полную информацию о подарке через Bot API.
        # Это временное решение до официального запуска Gifts API.
        
        # Определяем стоимость подарка
        stars_amount = detect_gift_value(gift)
        
        # Начисляем звёзды
        await update_user_balance(user_id, stars=stars_amount)
        
        # Логируем транзакцию
        await log_transaction(
            user_id=user_id,
            type='deposit',
            amount=stars_amount,
            currency='STARS',
            external_id=f"gift_{message.message_id}",
            status='completed',
            metadata={
                'source': 'telegram_gift',
                'gift_id': getattr(gift, 'id', 'unknown'),
                'message_id': message.message_id
            }
        )
        
        # Отправляем уведомление
        await message.answer(
            f"🎁 *Подарок получен!*\n\n"
            f"✅ На ваш счёт зачислено *{stars_amount:,} ⭐*\n\n"
            f"Спасибо за подарок! 🎉",
            parse_mode='Markdown'
        )
        
        logger.info(f"Gift processed: user={user_id}, stars={stars_amount}, msg={message.message_id}")
        
    except Exception as e:
        logger.error(f"Error processing gift: {e}", exc_info=True)
        await message.answer(
            "❌ Ошибка обработки подарка. Обратитесь в поддержку."
        )


def detect_gift_value(gift) -> int:
    """
    Определяет стоимость подарка в звёздах
    
    Логика:
    1. Пытаемся найти по ID подарка (если API предоставит)
    2. Определяем по стоимости в Telegram Stars (fallback)
    3. Возвращаем минимальное значение (500) по умолчанию
    """
    
    # Попытка 1: По ID подарка
    gift_id = getattr(gift, 'id', None)
    if gift_id and gift_id in GIFT_VALUES:
        return GIFT_VALUES[gift_id]
    
    # Попытка 2: По стоимости в Telegram Stars
    # ВАЖНО: Это поле может быть недоступно в текущей версии API
    stars_cost = getattr(gift, 'star_count', None) or getattr(gift, 'price', None)
    
    if stars_cost:
        if stars_cost <= 50:
            return GIFT_VALUES['1-50']
        elif stars_cost <= 200:
            return GIFT_VALUES['51-200']
        elif stars_cost <= 500:
            return GIFT_VALUES['201-500']
        else:
            return GIFT_VALUES['501+']
    
    # Попытка 3: По тексту/описанию подарка (очень приблизительно)
    gift_name = getattr(gift, 'name', '').lower()
    if 'legendary' in gift_name or 'эпический' in gift_name:
        return 10000
    elif 'rare' in gift_name or 'редкий' in gift_name:
        return 5000
    elif 'special' in gift_name or 'особенный' in gift_name:
        return 2000
    
    # По умолчанию: минимальная награда
    logger.warning(f"Could not detect gift value, using default: gift={gift}")
    return 500


@router.message(Command("gift"))
async def gift_info(message: types.Message):
    """
    Информация о подарках и их ценности
    """
    await message.answer(
        "🎁 *Отправьте подарок боту и получите звёзды!*\n\n"
        "*Ценность подарков:*\n"
        "🎁 Обычный подарок → 500 ⭐\n"
        "💎 Редкий подарок → 2,000 ⭐\n"
        "✨ Эпический подарок → 5,000 ⭐\n"
        "👑 Легендарный подарок → 10,000 ⭐\n\n"
        "*Как отправить:*\n"
        "1. Откройте профиль бота\n"
        "2. Нажмите 'Подарить' (Gift)\n"
        "3. Выберите подарок из магазина Telegram\n"
        "4. Звёзды зачислятся автоматически!\n\n"
        "⚠️ Не все подарки могут быть доступны в вашем регионе.",
        parse_mode='Markdown'
    )


@router.message(Command("mygifts"))
async def my_gifts_history(message: types.Message):
    """
    История полученных подарков
    """
    from database.database import get_user_transactions
    
    user_id = message.from_user.id
    
    # Получаем последние транзакции типа "подарок"
    transactions = await get_user_transactions(
        user_id,
        transaction_type='deposit',
        limit=10
    )
    
    gift_txs = [
        tx for tx in transactions 
        if tx.get('metadata', {}).get('source') == 'telegram_gift'
    ]
    
    if not gift_txs:
        await message.answer(
            "🎁 У вас пока нет полученных подарков.\n\n"
            "Отправьте подарок боту, чтобы получить звёзды! /gift"
        )
        return
    
    # Формируем список
    gifts_text = "🎁 *Ваши полученные подарки:*\n\n"
    
    for i, tx in enumerate(gift_txs, 1):
        date = tx['created_at'].strftime('%d.%m.%Y %H:%M')
        amount = tx['amount']
        gifts_text += f"{i}. {date} → *+{amount:,} ⭐*\n"
    
    total_from_gifts = sum(tx['amount'] for tx in gift_txs)
    gifts_text += f"\n💰 *Всего получено:* {total_from_gifts:,} ⭐"
    
    await message.answer(gifts_text, parse_mode='Markdown')


# Webhook endpoint для обработки подарков через Backend API
# (если нужно обрабатывать через HTTP webhook, а не напрямую в боте)
async def process_gift_webhook(data: dict) -> dict:
    """
    Обработка webhook от backend API при получении подарка
    
    Args:
        data: {
            'user_id': int,
            'gift_id': str,
            'gift_stars_cost': int (optional)
        }
    
    Returns:
        {
            'success': bool,
            'stars_credited': int,
            'message': str
        }
    """
    try:
        user_id = data['user_id']
        gift_id = data.get('gift_id', 'unknown')
        stars_cost = data.get('gift_stars_cost')
        
        # Определяем стоимость
        if gift_id in GIFT_VALUES:
            stars = GIFT_VALUES[gift_id]
        elif stars_cost:
            # По стоимости в Telegram Stars
            if stars_cost <= 50:
                stars = 500
            elif stars_cost <= 200:
                stars = 2000
            elif stars_cost <= 500:
                stars = 5000
            else:
                stars = 10000
        else:
            stars = 500  # Default
        
        # Начисляем
        await update_user_balance(user_id, stars=stars)
        
        # Логируем
        await log_transaction(
            user_id=user_id,
            type='deposit',
            amount=stars,
            currency='STARS',
            external_id=f"gift_webhook_{gift_id}",
            status='completed',
            metadata={
                'source': 'telegram_gift',
                'gift_id': gift_id,
                'via': 'webhook'
            }
        )
        
        return {
            'success': True,
            'stars_credited': stars,
            'message': f'Зачислено {stars:,} звёзд за подарок!'
        }
        
    except Exception as e:
        logger.error(f"Error in gift webhook: {e}", exc_info=True)
        return {
            'success': False,
            'stars_credited': 0,
            'message': str(e)
        }

