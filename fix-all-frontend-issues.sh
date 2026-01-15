#!/bin/bash
set -e

echo "=== 🔧 ИСПРАВЛЕНИЕ ВСЕХ ПРОБЛЕМ ФРОНТЕНДА ==="
echo ""

echo "Проблемы:"
echo "1. Чёрный экран в слотах при нажатии 'Играть'"
echo "2. Пустой инвентарь (не грузятся призы)"
echo "3. Реферальная ссылка не прогружается"
echo "4. Статистика не работает"
echo ""

echo "Причины:"
echo "- Инвентарь использует user.id (UUID) вместо user.telegramId"
echo "- Рефералы используют useAppStore вместо useTelegramAuth"
echo "- ProfilePage аналогично"
echo ""

echo "=== ИСПРАВЛЕНИЕ 1: InventoryPage.tsx ==="
echo "Меняем user?.id на user?.telegramId для загрузки инвентаря..."
cat > /tmp/inventory-fix.txt << 'EOF'
  useEffect(() => {
    if (user?.telegramId) {
      loadInventory();
    }
  }, [user]);

  const loadInventory = async () => {
    if (!user?.telegramId) return;
    
    try {
      setIsLoading(true);
      const data = await getUserInventory(user.telegramId);
      setPrizes(data || []);
      setCurrentPage(1); // Сбрасываем на первую страницу
    } catch (error) {
      console.error('[INVENTORY] Error loading:', error);
    } finally {
      setIsLoading(false);
    }
  };
EOF

echo "✅ Патч для InventoryPage создан"
echo ""

echo "=== ИСПРАВЛЕНИЕ 2: ReferralsPage.tsx ==="
echo "Меняем useAppStore на useTelegramAuth и используем telegramId..."
cat > /tmp/referrals-fix.txt << 'EOF'
import { useTelegramAuth } from '@/hooks/useTelegramAuth';

export default function ReferralsPage() {
  const { user } = useTelegramAuth();  // Вместо useAppStore
  const { toast } = useToast();
  const [copied, setCopied] = useState(false);
  const [botName, setBotName] = useState('YourBot');

  const { data: stats, isLoading, refetch, isRefetching } = useQuery<ReferralStats>({
    queryKey: ['referrals', user?.telegramId],  // Используем telegramId
    enabled: !!user?.telegramId,
  });
EOF

echo "✅ Патч для ReferralsPage создан"
echo ""

echo "=== ИСПРАВЛЕНИЕ 3: ProfilePage.tsx ==="
echo "Меняем useAppStore на useTelegramAuth..."
cat > /tmp/profile-fix.txt << 'EOF'
import { useTelegramAuth } from '@/hooks/useTelegramAuth';

export default function ProfilePage() {
  const { user } = useTelegramAuth();  // Вместо useAppStore
  const [stats, setStats] = useState<UserStats | null>(null);
  const [history, setHistory] = useState<GameHistoryItem[]>([]);
  const [isLoading, setIsLoading] = useState(true);

  useEffect(() => {
    if (user?.telegramId) {
      loadData();
    }
  }, [user]);

  const loadData = async () => {
    if (!user?.telegramId) return;
    
    try {
      setIsLoading(true);
      const [statsData, historyData] = await Promise.all([
        getUserStats(user.telegramId),
        getUserHistory(user.telegramId, 10)
      ]);
      setStats(statsData);
      setHistory(historyData);
    } catch (error) {
      console.error('Error loading profile data:', error);
    } finally {
      setIsLoading(false);
    }
  };
EOF

echo "✅ Патч для ProfilePage создан"
echo ""

echo "=== ИНСТРУКЦИИ ДЛЯ ПРИМЕНЕНИЯ ИСПРАВЛЕНИЙ ==="
echo ""
echo "Файлы для редактирования:"
echo "1. tgapp/src/pages/InventoryPage.tsx"
echo "2. tgapp/src/pages/ReferralsPage.tsx"
echo "3. tgapp/src/pages/ProfilePage.tsx"
echo ""
echo "Изменения:"
echo ""
echo "📄 InventoryPage.tsx (строки 72-91):"
echo "   - Заменить user?.id на user?.telegramId в двух местах"
echo ""
echo "📄 ReferralsPage.tsx (строки 28 и 34):"
echo "   - Импортировать useTelegramAuth вместо useAppStore"
echo "   - Строка 28: const { user } = useTelegramAuth();"
echo "   - Строка 34: queryKey: ['referrals', user?.telegramId],"
echo "   - Строка 35: enabled: !!user?.telegramId,"
echo ""
echo "📄 ProfilePage.tsx:"
echo "   - Импортировать useTelegramAuth"
echo "   - Заменить useAppStore на useTelegramAuth"
echo "   - Использовать user?.telegramId везде вместо user?.id"
echo ""
echo "После внесения изменений выполните:"
echo "  cd tgapp"
echo "  npm run build"
echo "  cd .."
echo "  docker-compose restart nginx"
echo ""
echo "=== ✅ ДИАГНОСТИКА ЗАВЕРШЕНА ==="

