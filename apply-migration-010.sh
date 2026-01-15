#!/bin/bash

echo "================================"
echo "Applying migration 010..."
echo "================================"

# Copy migration to container
docker cp backend/migrations/010_add_quantity_and_management.sql 7d5a848bc816:/tmp/010.sql

# Apply migration
docker exec -it 7d5a848bc816 psql -U rich_bot_user -d rich_bot_db -f /tmp/010.sql

echo ""
echo "✅ Migration applied!"
echo ""
echo "Next steps:"
echo "1. Replace telegram-bot/admin.py with the new version"
echo "2. Rebuild bot: ./rebuild-bot.sh"
echo "3. Test /admin command in bot"

