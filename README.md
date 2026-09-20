# Telegram Store

Минимальное Rails-приложение для витрины Telegram-магазина.

## Что уже работает

- каталог опубликованных товаров;
- фильтр по категории и размеру;
- сортировка по цене;
- страница товара;
- модель категорий и товаров в PostgreSQL;
- загрузка изображения через Active Storage;
- базовый CRUD товаров в `/admin/products`.

## Локальный запуск

1. Установить Ruby, Rails и PostgreSQL.
2. Создать базу `tg_store_development` и пользователя из `config/database.yml`.
3. Выполнить:

```powershell
bundle install
bin/rails db:prepare
bin/rails db:seed
bin/rails server
```

Каталог будет доступен по адресу `http://localhost:3000`, админская заготовка — по `/admin/products`.

## TODO

- добавить аутентификацию администраторов;
- подключить Telegram Mini App и deep-link для связи с магазином;
- добавить остатки и управление доступностью;
- перенести Active Storage с локального диска в S3-совместимое хранилище;
- добавить настройки брендинга магазина;
- добавить request/model tests.
