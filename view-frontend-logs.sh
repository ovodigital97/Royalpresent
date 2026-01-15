#!/bin/bash
# View frontend (tgapp) logs - Nginx access and error logs

echo "==========================================================="
echo "FRONTEND (TGAPP) LOGS VIEWER"
echo "==========================================================="

cd /home/contractor/rich_bot

echo ""
echo "Available log options:"
echo "1. Nginx access logs (all requests)"
echo "2. Nginx error logs (errors only)"
echo "3. Backend logs (API calls)"
echo "4. Live tail of all logs"
echo ""

# Function to show Nginx logs
show_nginx_logs() {
    echo ""
    echo "==========================================================="
    echo "NGINX ACCESS LOGS (last 50 lines)"
    echo "==========================================================="
    docker exec casminiapp-nginx cat /var/log/nginx/access.log | tail -50
    
    echo ""
    echo "==========================================================="
    echo "NGINX ERROR LOGS (last 50 lines)"
    echo "==========================================================="
    docker exec casminiapp-nginx cat /var/log/nginx/error.log | tail -50
}

# Function to show backend logs
show_backend_logs() {
    echo ""
    echo "==========================================================="
    echo "BACKEND LOGS (last 50 lines)"
    echo "==========================================================="
    docker logs casminiapp-backend --tail 50
}

# Function to tail all logs live
tail_live() {
    echo ""
    echo "==========================================================="
    echo "LIVE LOG MONITORING (Ctrl+C to stop)"
    echo "==========================================================="
    echo ""
    echo "[BACKEND LOGS]"
    docker logs -f casminiapp-backend --tail 20 &
    BACKEND_PID=$!
    
    echo ""
    echo "[NGINX ACCESS LOGS]"
    docker exec casminiapp-nginx tail -f /var/log/nginx/access.log &
    NGINX_PID=$!
    
    # Wait for Ctrl+C
    trap "kill $BACKEND_PID $NGINX_PID 2>/dev/null" EXIT
    wait
}

# If argument provided
case "$1" in
    "nginx")
        show_nginx_logs
        ;;
    "backend")
        show_backend_logs
        ;;
    "live")
        tail_live
        ;;
    *)
        # Show all by default
        show_nginx_logs
        show_backend_logs
        
        echo ""
        echo "==========================================================="
        echo "USAGE:"
        echo "==========================================================="
        echo "./view-frontend-logs.sh nginx    - Show only Nginx logs"
        echo "./view-frontend-logs.sh backend  - Show only Backend logs"
        echo "./view-frontend-logs.sh live     - Live monitoring (Ctrl+C to stop)"
        ;;
esac

echo ""
echo "==========================================================="
echo "Frontend URL: https://your-domain.com"
echo "Backend API: http://localhost:3000"
echo "==========================================================="

