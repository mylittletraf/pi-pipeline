# pi-pipeline

[EN](README.md)

> Полностью автоматизированный workflow для разработки на основе
> [pi](https://pi.dev) и
> [pi-subagents](https://pi.dev/packages/pi-subagents).
> Берёт идею проекта и проводит её через этапы:
> спецификация → архитектура → реализация эпиков
> с автоматическим ревью и git-коммитами для каждого эпика.

## Требования

- Linux, macOS или WSL
- bash, curl, git, jq, awk, sed (обычно уже установлены)
- Установленный и настроенный **pi** с провайдером модели
  (Anthropic / OpenAI / и т.д.)

Если pi ещё не установлен:

```bash
npm install -g @earendil-works/pi-coding-agent
pi                              # при первом запуске предложит настройку провайдера
```

Документация pi: https://pi.dev/docs/latest

## Установка pi-pipeline

```bash
curl -fsSL https://raw.githubusercontent.com/mylittletraf/pi-pipeline/master/install.sh | bash
```

Установка и немедленный запуск нового проекта в текущей директории:

```bash
curl -fsSL https://raw.githubusercontent.com/mylittletraf/pi-pipeline/master/install.sh | bash -s -- --start
```

Проверка install.sh перед запуском (рекомендуется):

```bash
curl -fsSL https://raw.githubusercontent.com/mylittletraf/pi-pipeline/master/install.sh -o install.sh
less install.sh
bash install.sh
```

## Что устанавливается

| Компонент | Расположение | Назначение |
|---|---|---|
| pi-subagents | расширение pi | делегирование worker / reviewer / oracle / planner |
| pi-intercom | расширение pi | эскалация child → parent (опционально) |
| phase prompts | `~/.config/pi-pipeline/prompts/` | промты для spec / design / bootstrap |
| `pi-pipeline.sh` | `~/.config/pi-pipeline/` | основной orchestrator |
| `pi-pipeline` | `~/.local/bin/` | тонкая обёртка |

Не используется `sudo`. Ничего не устанавливается вне домашней директории.
Сам `pi` не изменяется.

## Быстрый старт

```bash
mkdir my-project && cd my-project
pi-pipeline
```

Если файл `idea.md` отсутствует, pipeline попросит ввести идею проекта
прямо в терминале (многострочный ввод, завершение через Ctrl-D).
Либо можно заранее создать `idea.md`.

После получения идеи pipeline запускает 4 фазы:

1. **Phase 0** — `idea.md` → `project_spec.md`  
   Агент анализирует идею, задаёт ≤10 уточняющих вопросов одним блоком
   (можно ответить `"use defaults"`), затем создаёт структурированное ТЗ.  
   **Спецификацию нужно подтвердить вручную.**

2. **Phase 1** — `project_spec.md` → `PROJECT_STATE.md`  
   Агент проектирует архитектуру и разбивает работу на эпики (E01…E0N).  
   **План нужно подтвердить вручную.**

3. **Phase 2** — генерация `AGENTS.md` и конфигов `.pi/`  
   Конфигурация адаптируется под выбранный стек
   (Python / TS / Rust / Go и т.д.).  
   Выполняется без взаимодействия.

4. **Epic loop** — цикл реализации эпиков  
   oracle проверяет план → worker реализует →
   review-loop (до 3 итераций) → git commit.  
   На каждом эпике процесс полностью автоматический,
   пока не возникнет ошибка ревью.

## Режимы работы

```bash
pi-pipeline                       # интерактивные подтверждения между фазами
pi-pipeline --yolo                # без подтверждений, агент принимает решения сам
pi-pipeline --from-phase 1        # пропустить Phase 0 (spec уже существует)
pi-pipeline --from-phase 2        # только конфиги + epic loop
pi-pipeline --from-phase epics    # только epic loop
pi-pipeline --from-epic E05       # продолжить с конкретного эпика
```

## Поддержка разных стеков

Промты автоматически определяют стек и выбирают канонические инструменты:

| Стек | Тесты | Линтер | Форматирование | Типизация |
|---|---|---|---|---|
| Python | pytest | ruff check | ruff format | mypy |
| TypeScript | vitest/jest | eslint | prettier | tsc |
| Rust | cargo test | clippy | rustfmt | compiler |
| Go | go test | golangci-lint | gofmt | compiler |

## Структура проекта

```text
my-project/
├── idea.md                    # исходная идея проекта
├── project_spec.md            # результат Phase 0
├── PROJECT_STATE.md           # результат Phase 1, обновляется по эпикам
├── AGENTS.md                  # результат Phase 2
├── .pi/
│   ├── settings.json
│   ├── reviewer.systemprompt.md
│   └── build-settings.sh
├── .work/                     # gitignored
│   ├── review-E0X.json
│   ├── impl-report-E0X.md
│   └── pipeline-logs/
├── review_E01.md              # ревью по эпикам
├── ...
└── <исходный код проекта>     # генерируется по эпикам
```

## Условия остановки pipeline

Pipeline останавливается и ждёт пользователя в следующих случаях:

- review-loop не сошёлся за 3 итерации
- тесты дважды подряд не проходят после попыток исправления
- CRITICAL/HIGH расхождение со спецификацией требует изменения архитектуры
- конфликт зависимостей требует ручного pinning версий
- UI/GUI-эпик требует визуальной проверки человеком
- пользователь нажал `N` при подтверждении

Продолжение работы:

```bash
pi-pipeline --from-epic E05
```

## Безопасность

- Установщик использует pipe в bash. При необходимости сначала проверьте скрипт.
- Pipeline пишет файлы только в:
  - директорию проекта
  - `~/.config/pi-pipeline/`
  - `~/.local/bin/`
- `sudo` никогда не используется.
- Агенты делают только локальные git-коммиты.
  Никаких:
  - `git push`
  - `npm publish`
  - `docker push`
  - release artifacts

  Эти действия всегда выполняются вручную.

## Кастомизация

| Что изменить | Как |
|---|---|
| Использовать другую директорию промтов | `export PIPELINE_PROMPTS_DIR=/path` |
| Использовать fork | `export PI_PIPELINE_REPO=https://raw.githubusercontent.com/YOU/fork/main` |
| Изменить severity / формат вывода | редактировать промты в `~/.config/pi-pipeline/prompts/` |
| Изменить max rounds review-loop | редактировать `run_epic` prompt в `~/.config/pi-pipeline/pi-pipeline.sh` |

## Удаление

```bash
rm -rf ~/.config/pi-pipeline ~/.local/bin/pi-pipeline
pi uninstall pi-subagents 2>/dev/null || true
pi uninstall pi-intercom 2>/dev/null || true
```

Сам `pi` останется установленным.

## Лицензия

MIT

