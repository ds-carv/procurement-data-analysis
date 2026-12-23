# Script utilitário para iniciar o PostgreSQL no Docker
Write-Host "Iniciando PostgreSQL 16 com Schemas Medalhão..." -ForegroundColor Cyan
docker compose -f docker/docker-compose.yml up -d

Write-Host "`nAguardando o banco ficar pronto para conexões..." -ForegroundColor Yellow
Start-Sleep -Seconds 5

Write-Host "`nBanco de dados pronto!" -ForegroundColor Green
Write-Host "Host: localhost | Porta: 5432 | Database: procurement_dw | User: procurement_admin" -ForegroundColor White
