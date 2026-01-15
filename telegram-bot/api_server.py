"""
HTTP API сервер для взаимодействия Backend <-> Telegram Bot
Принимает запросы на создание invoice и другие операции
"""

from aiohttp import web
import os
import logging
from contextvars import ContextVar

logger = logging.getLogger(__name__)

WEBHOOK_SECRET = os.getenv('TELEGRAM_WEBHOOK_SECRET', 'dev-secret-123')

# ContextVar для хранения бота
bot: ContextVar = ContextVar('bot', default=None)


async def check_auth(request):
    """Проверка авторизации"""
    auth = request.headers.get('Authorization', '')
    expected = f'Bearer {WEBHOOK_SECRET}'
    
    if auth != expected:
        logger.warning(f"[AUTH] Unauthorized request! Received: {auth[:15]}..., Expected: {expected[:15]}...")
        raise web.HTTPForbidden(text='Unauthorized')


async def create_invoice_handler(request):
    """
    POST /create-invoice
    Создать Telegram Stars invoice
    
    Body: {
        "user_id": 123456,
        "amount": 1000,
        "stars_to_pay": 200
    }
    """
    await check_auth(request)
    
    try:
        data = await request.json()
        user_id = int(data['user_id'])
        amount = int(data['amount'])
        stars_to_pay = int(data['stars_to_pay'])
        
        # Получаем бота из контекста
        current_bot = bot.get()
        if not current_bot:
            return web.json_response({
                'success': False,
                'message': 'Bot not initialized'
            }, status=500)
        
        # Создаём invoice напрямую
        from aiogram.types import LabeledPrice
        import time
        
        payload = f"stars_{user_id}_{amount}_{int(time.time())}"
        prices = [LabeledPrice(label=f"{amount:,} ⭐", amount=stars_to_pay)]
        
        await current_bot.send_invoice(
            chat_id=user_id,
            title=f"Пополнение на {amount:,} звёзд",
            description=f"Получите {amount:,} ⭐ на ваш счёт в Rich Bot",
            payload=payload,
            currency="XTR",
            prices=prices,
            start_parameter="deposit"
        )
        
        logger.info(f"[API] Invoice created: user={user_id}, amount={amount}")
        
        return web.json_response({
            'success': True,
            'message': f'Invoice sent to user {user_id}'
        }, status=200)
            
    except Exception as e:
        logger.error(f"[API] Error in create_invoice: {e}", exc_info=True)
        return web.json_response({
            'success': False,
            'message': str(e)
        }, status=500)


async def health_handler(request):
    """GET /health - Health check"""
    return web.json_response({
        'status': 'ok',
        'service': 'telegram-bot-api'
    })


async def gift_webhook_handler(request):
    """
    POST /gift-webhook
    Webhook для обработки подарков (если нужно через backend)
    """
    await check_auth(request)
    
    try:
        data = await request.json()
        
        # TODO: Implement gift processing
        logger.info(f"[API] Gift webhook received: {data}")
        
        return web.json_response({
            'success': True,
            'message': 'Gift webhook received'
        })
        
    except Exception as e:
        logger.error(f"[API] Error in gift_webhook: {e}", exc_info=True)
        return web.json_response({
            'success': False,
            'message': str(e)
        }, status=500)


def create_app():
    """Создать aiohttp приложение"""
    app = web.Application()
    
    # Routes
    app.router.add_post('/create-invoice', create_invoice_handler)
    app.router.add_post('/gift-webhook', gift_webhook_handler)
    app.router.add_get('/health', health_handler)
    
    return app


async def start_api_server(host='0.0.0.0', port=8000):
    """
    Запустить HTTP API сервер
    Вызывается в bot.py после запуска бота
    """
    app = create_app()
    
    runner = web.AppRunner(app)
    await runner.setup()
    
    site = web.TCPSite(runner, host, port)
    await site.start()
    
    logger.info(f"🌐 API Server started on http://{host}:{port}")
    
    return runner


if __name__ == '__main__':
    # Для тестирования
    web.run_app(create_app(), host='127.0.0.1', port=8000)

