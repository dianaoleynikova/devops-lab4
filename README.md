# Лабораторна робота №4 — IaC: Terraform + Ansible

## Архітектура

```
client → nginx (VM1 worker, :80) → Node.js app (:3000) → PostgreSQL (VM2 db, :5432)
```

| Компонент    | VM       | Адреса      | Порт |
|--------------|----------|-------------|------|
| nginx        | worker   | 0.0.0.0     | 80   |
| web app      | worker   | 127.0.0.1   | 3000 |
| PostgreSQL   | db       | VM IP       | 5432 |

## Структура репозиторію

```
├── terraform/                  # Provisioning — 2 ВМ через libvirt
│   ├── main.tf
│   ├── variables.tf
│   ├── outputs.tf
│   └── cloud-init/
│       ├── worker-user-data.yaml
│       └── db-user-data.yaml
├── ansible/                    # Configuration management
│   ├── site.yml                # Головний playbook
│   ├── inventory.py            # Динамічний inventory (читає terraform output)
│   ├── group_vars/all.yml
│   └── roles/
│       ├── common/             # Спільні задачі: користувачі, gradebook
│       ├── worker/             # nginx, Node.js app, sudoers
│       └── db/                 # PostgreSQL, pg_hba, UFW
└── app/                        # Вихідний код застосунку
    └── src/
        ├── index.js
        └── health.js
```

## Передумови

- KVM/QEMU + libvirt встановлено на хост-машині
- Terraform >= 1.5
- Ansible >= 2.14
- Два SSH-ключі: один для студента, один для ansible-автоматизації

## Крок 1 — Provisioning (Terraform)

```bash
cd terraform

# Скопіюй і заповни змінні
cp terraform.tfvars.example terraform.tfvars
nano terraform.tfvars

# Розгорни ВМ
terraform init
terraform apply
```

Після `apply` Terraform виведе IP-адреси обох ВМ:

```
worker_ip = "192.168.100.101"
db_ip     = "192.168.100.102"
```

## Крок 2 — Configuration Management (Ansible)

Використовується статичний inventory (`inventory.ini`) з реальними IP двох VM:

| VM | Роль | IP |
|----|------|----|  
| Diana (Ubuntu 24.04) | worker — nginx + Node.js | 10.211.55.11 |
| Runner (Ubuntu 26.04) | db — PostgreSQL | 10.211.55.8 |

```bash
cd ansible

# Перевір що inventory читається
ansible-inventory -i inventory.ini --list

# Запусти playbook
ansible-playbook -i inventory.ini site.yml
```

> Повторний запуск є ідемпотентним — якщо конфігурація вже відповідає опису, змін не буде.

> **Примітка щодо Terraform:** `.tf` файли описують інфраструктуру декларативно (IaC). У даному розгортанні VM вже існують, тому Ansible запускається напряму проти реальних машин.

## Перевірка

```bash
# Liveness
curl http://<worker_ip>/health/alive

# Readiness (перевіряє зв'язок з DB)
curl http://<worker_ip>/health/ready

# API
curl http://<worker_ip>/tasks
```

## Користувачі в системі

| Користувач | ВМ          | Права                                      | Пароль    |
|------------|-------------|---------------------------------------------|-----------|
| ansible    | обидві      | sudo без пароля                            | —         |
| teacher    | обидві      | sudo з паролем                             | 12345678  |
| app        | worker      | системний, без shell                       | —         |
| operator   | worker      | sudo лише для tasktracker/nginx сервісів   | 12345678  |

Команди, доступні `operator` через sudo:

```bash
sudo systemctl start tasktracker
sudo systemctl stop tasktracker
sudo systemctl restart tasktracker
sudo systemctl status tasktracker
sudo systemctl reload nginx
```

## Безпека

- PostgreSQL доступний лише з IP воркера (`pg_hba.conf` + UFW rule)
- Застосунок слухає тільки на `127.0.0.1` — зовні недоступний
- Весь зовнішній трафік проходить через nginx на порту 80
