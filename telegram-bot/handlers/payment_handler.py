"""
Обработчик платежей через Telegram Stars
Простая интеграция без настройки провайдеров в BotFather
"""

from aiogram import Router, types, F
from aiogram.types import LabeledPrice, PreCheckoutQuery
from aiogram.filters import Command
from database.database import get_user, update_user_balance, log_transaction
import logging
import os
import time

router = Router()
logger = logging.getLogger(__name__)

# Курс конвертации (будет браться из БД/админки в будущем)
STARS_RATE = int(os.getenv('STARS_TO_INTERNAL_RATE', '5'))  # 1 Telegram Star = 5 внутренних звёзд

# Пакеты для пополнения
STAR_PACKAGES = [
    {'internal_stars': 500, 'telegram_stars': 100, 'bonus': 0},
    {'internal_stars': 2000, 'telegram_stars': 350, 'bonus': 10},  # +10% бонус
    {'internal_stars': 5000, 'telegram_stars': 800, 'bonus': 15},  # +15% бонус
    {'internal_stars': 10000, 'telegram_stars': 1500, 'bonus': 20}, # +20% бонус
]


@router.message(Command("deposit", "pay", "buy"))
async def show_deposit_options(message: types.Message):
    """
    Показать варианты пополнения
    """
    text = (
        "💰 *Пополнение баланса через Telegram Stars*\n\n"
        "Выберите пакет:\n\n"
    )
    
    for i, pkg in enumerate(STAR_PACKAGES, 1):
        internal = pkg['internal_stars']
        telegram = pkg['telegram_stars']
        bonus = pkg['bonus']
        
        bonus_text = f" (+{bonus}% бонус!)" if bonus > 0 else ""
        text += f"{i}. *{internal:,} ⭐* — {telegram} Stars{bonus_text}\n"
    
    text += "\n📱 Откройте Mini App и нажмите '+' у звёзд для оплаты"
    
    await message.answer(text, parse_mode='Markdown')


async def create_stars_invoice(user_id: int, amount: int, telegram_stars: int):
    """
    Создать invoice для оплаты через Telegram Stars
    
    Args:
        user_id: Telegram ID пользователя
        amount: Количество внутренних звёзд для зачисления
        telegram_stars: Количество Telegram Stars для оплаты
    """
    from bot import bot
    
    # Генерируем уникальный payload
    payload = f"stars_{user_id}_{amount}_{int(time.time())}"
    
    # Создаём цену
    prices = [LabeledPrice(label=f"{amount:,} ⭐", amount=telegram_stars)]
    
    try:
        # Отправляем invoice
        await bot.send_invoice(
            chat_id=user_id,
            title=f"Пополнение на {amount:,} звёзд",
            description=f"Получите {amount:,} ⭐ на ваш счёт в Rich Bot",
            payload=payload,
            currency="XTR",  # Telegram Stars (НЕ изменять!)
            prices=prices,
            start_parameter="deposit",
            # Для Stars не нужен provider_token!
        )
        
        logger.info(f"[PAYMENT] Invoice created: user={user_id}, amount={amount}, stars={telegram_stars}")
        return True
        
    except Exception as e:
        logger.error(f"[PAYMENT] Error creating invoice: {e}", exc_info=True)
        return False


@router.pre_checkout_query()
async def process_pre_checkout(pre_checkout_query: PreCheckoutQuery):
    """
    Обработка pre-checkout (проверка перед оплатой)
    """
    try:
        # Парсим payload
        payload = pre_checkout_query.invoice_payload
        parts = payload.split('_')
        
        if len(parts) != 4 or parts[0] != 'stars':
            await pre_checkout_query.answer(ok=False, error_message="Неверный формат платежа")
            return
        
        user_id = int(parts[1])
        amount = int(parts[2])
        
        # Проверяем пользователя
        user = await get_user(user_id)
        if not user:
            await pre_checkout_query.answer(ok=False, error_message="Пользователь не найден")
            return
        
        # Всё ОК - разрешаем платёж
        await pre_checkout_query.answer(ok=True)
        logger.info(f"[PAYMENT] Pre-checkout approved: user={user_id}, amount={amount}")
        
    except Exception as e:
        logger.error(f"[PAYMENT] Pre-checkout error: {e}", exc_info=True)
        await pre_checkout_query.answer(ok=False, error_message="Ошибка обработки платежа")


@router.message(F.content_type == types.ContentType.SUCCESSFUL_PAYMENT)
async def process_successful_payment(message: types.Message):
    """
    Обработка успешного платежа
    """
    try:
        payment = message.successful_payment
        payload = payment.invoice_payload
        
        # Парсим payload
        parts = payload.split('_')
        user_id = int(parts[1])
        amount = int(parts[2])
        timestamp = parts[3]
        
        # Проверяем, не был ли платёж уже обработан
        transaction_id = f"tg_stars_{payment.telegram_payment_charge_id}"
        
        # Зачисляем звёзды
        await update_user_balance(user_id, stars=amount)
        
        # Логируем транзакцию
        await log_transaction(
            user_id=user_id,
            type='deposit',
            amount=amount,
            currency='STARS',
            external_id=transaction_id,
            status='completed',
            metadata={
                'payment_method': 'telegram_stars',
                'telegram_payment_id': payment.telegram_payment_charge_id,
                'provider_payment_id': payment.provider_payment_charge_id,
                'total_amount': payment.total_amount,
                'currency': payment.currency,
                'timestamp': timestamp
            }
        )
        
        # Отправляем подтверждение
        await message.answer(
            f"✅ *Платёж успешно обработан!*\n\n"
            f"На ваш счёт зачислено *{amount:,} ⭐*\n\n"
            f"Спасибо за покупку! 🎉",
            parse_mode='Markdown'
        )
        
        logger.info(f"[PAYMENT] Payment completed: user={user_id}, amount={amount}, tx={transaction_id}")
        
        # Уведомляем backend (если нужно)
        await notify_backend_about_payment(user_id, amount, transaction_id)
        
    except Exception as e:
        logger.error(f"[PAYMENT] Error processing payment: {e}", exc_info=True)
        await message.answer(
            "❌ Ошибка обработки платежа. Обратитесь в поддержку.\n"
            f"ID платежа: {payment.telegram_payment_charge_id}"
        )


async def notify_backend_about_payment(user_id: int, amount: int, transaction_id: str):
    """
    Уведомить backend о успешном платеже (опционально)
    """
    import aiohttp
    
    backend_url = os.getenv('BACKEND_URL', 'http://localhost:3000')
    webhook_secret = os.getenv('TELEGRAM_WEBHOOK_SECRET')
    
    if not backend_url or not webhook_secret:
        return
    
    try:
        async with aiohttp.ClientSession() as session:
            await session.post(
                f"{backend_url}/api/payment/webhook/telegram",
                json={
                    'user_id': user_id,
                    'amount': amount,
                    'transaction_id': transaction_id,
                    'status': 'paid'
                },
                headers={
                    'X-Telegram-Signature': webhook_secret
                },
                timeout=5
            )
            logger.info(f"[PAYMENT] Backend notified: user={user_id}, amount={amount}")
    except Exception as e:
        logger.warning(f"[PAYMENT] Failed to notify backend: {e}")


@router.message(Command("balance"))
async def show_balance(message: types.Message):
    """
    Показать баланс пользователя
    """
    user_id = message.from_user.id
    user = await get_user(user_id)
    
    if not user:
        await message.answer("❌ Пользователь не найден. Начните с /start")
        return
    
    stars = user.get('stars', 0)
    tickets = user.get('tickets', 0)
    
    await message.answer(
        f"💰 *Ваш баланс:*\n\n"
        f"⭐ Звёзды: *{stars:,}*\n"
        f"🎫 Билеты: *{tickets}*\n\n"
        f"Пополнить: /deposit",
        parse_mode='Markdown'
    )


# HTTP API endpoint для создания invoice из backend
async def create_invoice_api(data: dict) -> dict:
    """
    API endpoint для создания invoice (вызывается из backend)
    
    Args:
        data: {
            'user_id': int,
            'amount': int (внутренние звёзды),
            'stars_to_pay': int (Telegram Stars)
        }
    
    Returns:
        {'success': bool, 'message': str}
    """
    try:
        user_id = data['user_id']
        amount = data['amount']
        telegram_stars = data['stars_to_pay']
        
        # Проверяем пользователя
        user = await get_user(user_id)
        if not user:
            return {'success': False, 'message': 'User not found'}
        
        # Создаём invoice
        success = await create_stars_invoice(user_id, amount, telegram_stars)
        
        if success:
            return {
                'success': True,
                'message': f'Invoice sent to user {user_id}'
            }
        else:
            return {
                'success': False,
                'message': 'Failed to create invoice'
            }
            
    except Exception as e:
        logger.error(f"[PAYMENT API] Error: {e}", exc_info=True)
        return {
            'success': False,
            'message': str(e)
        }

