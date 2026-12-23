# Utilitário para execução rápida da suíte de Data Quality
Write-Host "Executando testes automatizados de Data Quality com Pytest..." -ForegroundColor Cyan
python -m pytest tests/test_data_quality.py -v --tb=short
