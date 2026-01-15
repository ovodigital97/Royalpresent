#!/bin/bash

echo "=== 🔧 ИСПРАВЛЕНИЕ ПРОБЛЕМЫ С ЛОКАЛЬНЫМ ХРАНИЛИЩЕМ ==="
echo ""

echo "Добавляем принудительную очистку localStorage при ошибке 'User not found'..."

# Модифицируем HomePage.tsx, чтобы очищать localStorage при ошибке
cat > /tmp/fix-home.patch << 'PATCH'
--- a/tgapp/src/pages/HomePage.tsx
+++ b/tgapp/src/pages/HomePage.tsx
@@ -1,6 +1,7 @@
 import { useEffect, useState } from 'react';
 import { useTelegramAuth } from '@/hooks/useTelegramAuth';
 import { useNavigate } from 'react-router-dom';
+import toast from 'react-hot-toast';
 
 export default function HomePage() {
   const { user, isLoading, error } = useTelegramAuth();
@@ -8,6 +9,18 @@ export default function HomePage() {
 
   useEffect(() => {
     if (!isLoading) {
+      // Если ошибка "User not found", очищаем localStorage и перезагружаем
+      if (error && error.toLowerCase().includes('user not found')) {
+        console.log('[FIX] Обнаружена ошибка User not found, очищаем localStorage...');
+        localStorage.clear();
+        toast.error('Пожалуйста, перезапустите приложение', {
+          duration: 5000
+        });
+        setTimeout(() => {
+          window.location.reload();
+        }, 2000);
+        return;
+      }
+      
       if (user) {
         navigate('/eggs');
       }
PATCH

echo ""
echo "✅ Патч создан"
echo ""
echo "ИНСТРУКЦИЯ ДЛЯ ПОЛЬЗОВАТЕЛЯ:"
echo "=============================="
echo ""
echo "Вариант 1 (БЫСТРЫЙ) - Очистить localStorage вручную:"
echo "1. Откройте приложение в Telegram"
echo "2. Нажмите на меню (три точки) → Developer Tools"
echo "3. Перейдите на вкладку Console"
echo "4. Введите команду: localStorage.clear()"
echo "5. Нажмите Enter"
echo "6. Закройте и снова откройте приложение"
echo ""
echo "Вариант 2 (АВТОМАТИЧЕСКИЙ) - Модифицировать код:"
echo "Применить изменения в HomePage.tsx, пересобрать фронтенд и перезапустить"
echo ""

