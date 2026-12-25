# Публикация EPLedger

## Workflows

- `ci.yml` — на push в любую ветку, pull request и вручную: проверка TOC, компиляция всех Lua-файлов `luac5.1 -p`, тесты `tests/test_core.lua`, `tests/test_log.lua`, `tests/test_demo.lua`, package dry-run.
- `release.yml` — на тег `v*`: вызывает CI, проверяет совпадение тега с `## Version` в `EPLedger/EPLedger.toc`, требует файл `.github/release-notes/<tag>.md`, собирает `EPLedger-<tag>.zip` через `.github/scripts/package_addon.py` и публикует GitHub Release.
- `discord-commits.yml` — на push в любую ветку отправляет коммиты в канал коммитов.
- `discord-release.yml` — после публикации релиза, как reusable workflow после `publish` и вручную через `workflow_dispatch` (поле `tag` — например `v8.1.0`). Рисует карточку `.github/scripts/discord_release.py` и отправляет её с текстом `.github/release-notes/<tag>.md`.

## Секреты и переменные

Секреты GitHub Actions задаются **в каждом репозитории отдельно**, поэтому их нужно указать и в `Foximeant/EPGP` (Settings → Secrets and variables → Actions):

| Имя | Тип | Назначение |
|---|---|---|
| `DISCORD_WEBHOOK_COMMITS` | secret | вебхук канала уведомлений о коммитах |
| `DISCORD_WEBHOOK_RELEASES` | secret | вебхук канала анонсов релизов |
| `DISCORD_WEBHOOK` | secret, необязательно | старый общий fallback, если не заданы два вебхука выше |
| `DISCORD_RELEASE_ROLE_ID` | variable | numeric ID роли Discord для пинга в релизах; без него анонс уходит без пинга |

Без вебхука соответствующий шаг не падает, а выводит `::notice::` и пропускается. Для анонса без PNG можно запустить `discord-release.yml` вручную с уже опубликованным тегом.

## Локальные команды

```text
python tests/check_tocs.py
python tests/check_tocs.py --tag v8.1.0
python .github/scripts/package_addon.py EPLedger-local.zip
python .github/scripts/discord_release.py --dry-run --tag v8.1.0 --card release-card.png
```

Для тестов нужен `lua5.1` (в CI ставится автоматически), для карточки — `Pillow>=10,<12`. Запускайте команды из корня репозитория.
