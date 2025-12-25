#!/bin/bash
#
# Stop Local Development Environment
#

set -e

echo "=========================================="
echo "Stopping Vaultwarden Local Environment"
echo "=========================================="
echo ""

# Check if services are running
if ! docker compose -f docker-compose.yml -f docker-compose.dev.yml ps | grep -q "Up"; then
    echo "ℹ️  No services are running"
    exit 0
fi

# Ask for confirmation if user wants to delete data
echo "How do you want to stop?"
echo "1) Stop services (keep data) - DEFAULT"
echo "2) Stop and remove all data (fresh start next time)"
echo ""
read -p "Enter choice [1-2] (default: 1): " choice
choice=${choice:-1}

if [ "$choice" == "2" ]; then
    echo ""
    read -p "⚠️  This will DELETE all vault data! Are you sure? [y/N]: " confirm
    if [ "$confirm" == "y" ] || [ "$confirm" == "Y" ]; then
        echo "🗑️  Stopping and removing all data..."
        docker compose -f docker-compose.yml -f docker-compose.dev.yml down -v
        echo "✅ All data removed"
    else
        echo "Cancelled. Stopping services but keeping data..."
        docker compose -f docker-compose.yml -f docker-compose.dev.yml down
        echo "✅ Services stopped (data preserved)"
    fi
else
    echo "🛑 Stopping services (data will be preserved)..."
    docker compose -f docker-compose.yml -f docker-compose.dev.yml down
    echo "✅ Services stopped"
fi

echo ""
echo "Restore production Caddyfile? (if you have one)"
if [ -f Caddyfile.production.backup ]; then
    read -p "Restore Caddyfile.production.backup? [y/N]: " restore
    if [ "$restore" == "y" ] || [ "$restore" == "Y" ]; then
        mv Caddyfile.production.backup Caddyfile
        echo "✅ Restored production Caddyfile"
    fi
fi

echo ""
echo "To start again, run: ./start-local.sh"

