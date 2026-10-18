# Локальная проверка production через Docker

Нужен Docker Desktop с запущенным Linux Engine и Docker Compose.
`Dockerfile` собирает Rails без development/test gems; `compose.yaml` запускает
его вместе с PostgreSQL 17. Это локальная проверка: HTTP доступен только
на `127.0.0.1:3000`, HTTPS и reverse proxy для сервера ещё нужно настроить.

## Первый запуск

В PowerShell из корня проекта:

```powershell
Copy-Item .env.example .env
ruby -rsecurerandom -e 'puts SecureRandom.hex(32)'
ruby -rsecurerandom -e 'puts SecureRandom.hex(64)'
```

Скопируйте первое случайное значение в `POSTGRES_PASSWORD` в `.env`, второе —
в `SECRET_KEY_BASE`. Если нужна админка, заполните `ADMIN_EMAIL` и
`ADMIN_PASSWORD` (не менее 12 символов). Используйте отдельный пароль.
Не коммитьте `.env`; он исключён из Git и Docker build context.
Compose читает `.env` и передаёт перечисленные в `environment` значения
контейнерам; сам Rails по-прежнему не загружает этот файл.
Переменные текущего PowerShell имеют приоритет над значениями `.env`.

```powershell
docker compose config --quiet
docker compose build
docker compose up -d db
docker compose run --rm web ruby bin/rails db:prepare
docker compose up -d web
docker compose ps
```

Новая база получает seeds: `main`, `second`, состояния, баннеры и, если
заданы обе переменные администратора, доступ только к основному магазину. Для существующей
подготовленной базы изменения seeds применяются отдельно:

```powershell
docker compose run --rm web ruby bin/rails db:seed
```

Откройте `http://localhost:3000` и `http://second.localhost:3000`.
Вход в админку — `/admin/login`. Если система не разрешает `second.localhost`,
сопоставьте его с `127.0.0.1` в локальном hosts. С телефона этот Compose
недоступен: порт намеренно опубликован только на loopback компьютера.
Для заказа задайте `telegram_username` соответствующего магазина через консоль.

Для второго магазина назначьте отдельного владельца. Compose передаёт значения
из текущего PowerShell только при явном `-e`:

```powershell
$storeOwnerCredential = Get-Credential -Message "Отдельный владелец второго магазина (email и пароль от 12 символов)"
$env:STORE_OWNER_EMAIL = $storeOwnerCredential.UserName
$env:STORE_OWNER_PASSWORD = $storeOwnerCredential.GetNetworkCredential().Password
try {
    docker compose run --rm -e STORE_SLUG=second -e STORE_OWNER_EMAIL -e STORE_OWNER_PASSWORD web ruby bin/rails stores:owner
} finally {
    Remove-Item Env:STORE_OWNER_EMAIL, Env:STORE_OWNER_PASSWORD
    Remove-Variable storeOwnerCredential
}
```

Задача `stores:owner` работает с существующим магазином, создаёт аккаунт или
проверяет пароль существующего и назначает роль владельца только выбранного
магазина. Для независимых клиентов используйте разные email и пароли.
Она не удаляет других участников. Исправление seeds не отзывает уже выданные
права: проверьте их отдельно по инструкции в [MULTI_STORE.md](MULTI_STORE.md).

## Управление и проверка сохранения данных

```powershell
docker compose logs --tail 100 web
docker compose exec web ruby bin/rails console
docker compose stop
docker compose up -d
```

Создайте товар и загрузите фотографию, затем пересоздайте web:

```powershell
docker compose up -d --force-recreate web
```

Проверьте товар и фотографию. База хранится в `postgres_data`, вложения —
в `store_storage`. Обычный `docker compose down` сохраняет тома.
Команда `down -v` удаляет их вместе с данными: для обновления она не нужна.
Тома не заменяют резервные копии. Файлы оформления входят в образ:
изменения исходников требуют пересборки, live reload не включён.

Для обновления:

```powershell
docker compose build
docker compose run --rm web ruby bin/rails db:migrate
docker compose up -d web
```

Миграции запускаются отдельным шагом, не при каждом старте контейнера.
Смена `POSTGRES_PASSWORD` в `.env` не меняет пароль роли в существующем томе
PostgreSQL: его нужно менять согласованно в самой базе. Сохраняйте
`SECRET_KEY_BASE` между обновлениями, иначе старые cookie станут недействительными.

## Отличия от публичного сервера

В локальном Compose явно задано `RAILS_FORCE_SSL=false`, чтобы HTTP и cookie
работали на компьютере. На публичном сервере уберите это переопределение,
настройте HTTPS-прокси и реальные домены. По умолчанию Rails требует HTTPS
и использует Secure cookie. PostgreSQL не публикует порт на хост.
Роль `tg_store`, создаваемая образом PostgreSQL для bootstrap, имеет повышенные
права; для сервера подготовьте отдельную ограниченную роль приложения.

Образ принимает `SECRET_KEY_BASE` из окружения без master key. При использовании
encrypted credentials нужен соответствующий ключ. Секреты не нужны при сборке.
`/up` проверяет загрузку Rails, но не выполняет SQL: PostgreSQL имеет отдельный
healthcheck. Compose ждёт готовности БД при запуске web, но не заменяет
мониторинг, резервирование и управление сбоями работающего сервера.

Инфраструктура публичного запуска описана в [PRODUCTION.md](PRODUCTION.md).
Семантика ожидания healthcheck и переменных проверена по документации Docker:
[порядок запуска](https://docs.docker.com/compose/how-tos/startup-order/),
[переменные окружения](https://docs.docker.com/compose/how-tos/environment-variables/variable-interpolation/).
