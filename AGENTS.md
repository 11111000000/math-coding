# AGENTS.md — math-coding v7

Активная линия — v7 в `next`. Дефект метода и документация идут в `main`,
смена контракта — в `next`. Не возвращай старые реализации без сценария и
отрицательного контроля.

Правка общего кода меняет метод для всех потребителей: такая правка идёт через
ритуал смены сборки (§7.12 плана архитектуры).

## Команды

```sh
nix develop
dune build --root .
dune runtest --root . --force
./_build/default/bin/mathc.exe --root . map
./_build/default/bin/mathc.exe --root . next
```

## Архитектура

- `lib/` — чистые типы и вычисления, без I/O.
- `format/` — строгие версионированные кодеки через библиотеки.
- `adapter/` — git, процессы, источники, изолированные проверки.
- `bin/` — маленький CLI, MCP и измеритель.
- `test/` — accepting и rejecting fixtures.
- `site/` — статический сайт (en + ru): `sh site/build.sh`, `sh site/check.sh`.
- `plugin/math-coding-console/` — панель над Math Coding в Paseo.
- `console/` — та же консоль локальной страницей в браузере.

Перед изменением прочти `skills/math-coding/references/METHODOLOGY.md`,
`AXIOMS.md`, `docs/ENGINEERING-PRACTICES.md` и `docs/V5-ARCHITECTURE-AND-PLAN.md`.
Каноническая методология самостоятельна; архитектура и измерения не заменяют её.

## Рабочий цикл

```sh
mathc init
mathc goal "ЦЕЛЬ" "SCOPE" "ВЛАДЕЛЕЦ"
mathc add ID "ТРЕБОВАНИЕ" "SCOPE" "ОПРОВЕРЖИТЕЛЬ" fact \
  --requirement "verifier:КОМАНДА" --control "ЛОМАЕТ_ПРЕДМЕТ"
mathc run
mathc map
mathc next
```

`run` исполняет проверки, записывает evidence и показывает verdict, состояния,
`uncovered` и одно следующее действие. Цель и владельца задаёт человек.
Дополнительные глаголы: `context`, `waive`, `record`, `install`, `doctor`,
`adopt`, `import-adr`, `import-junit`, `authorize`, `approve`, `re-evaluate`,
`review-source`, `mcp`. Их смысл — в `METHODOLOGY.md` (§4–§14);
`mathc help COMMAND` описывает отдельный глагол.

## Практики и запреты

Ветки, коммиты, слияния, релизы и публикация — `docs/ENGINEERING-PRACTICES.md`,
§10–§11. Правила, которые нарушить нельзя:

- Не добавлять параллельную модель или старую реализацию рядом с новой.
- Не использовать `filter_map` для потери ошибок формата.
- Не писать свои YAML/XML/Markdown-парсеры.
- Не менять живое дерево при `map`, `next`, `context` и controls.
- Не выдавать `Holds` без свежести, control reach `subject` и независимости.
- Не принимать evidence иной версии и не повышать доверие fallback'ом.
- Не добавлять команды и поля без accepting/rejecting fixtures.

После изменений проверь `git diff --check`, сборку, все тесты и фактический
сценарий пользователя. Красные проверки, непроверенный сценарий, подозрение на
секреты или запрет публикации останавливают commit, push и merge.

## Общий checkout — все задачи в отдельных деревьях

Каталог `/home/az/Projects/math-coding` — общий для всех агентов, поэтому
**каждая задача выполняется в собственном дереве** и никогда в общем checkout:

```sh
git worktree add ~/.paseo/worktrees/<slug> -b <type>/<slug> main
cd ~/.paseo/worktrees/<slug>
```

Правки, коммиты, `mathc run` с записью свидетельств и любые эксперименты живут
в этом дереве — так параллельные агенты не конфликтуют и ничья незакоммиченная
работа не попадает под чужой `reset`. В общем checkout запрещено переключать
ветки, коммитить, стэшить и править файлы; он читается только для `mathc map`,
`mathc next`, `mathc context` и чтения кода, и его голова всегда остаётся на
`main`.

Если общий checkout найден не на `main` — не исправляй его самостоятельно, не
делай `reset --hard` и не трогай чужой WIP: сообщи владельцу. Вспомогательный
`scripts/main-checkout-guard.sh` (запускает владелец) после тишины уводит
несохранённый WIP в помеченный stash и возвращает `main`; записи о нарушениях ведутся в
`.git/main-checkout-violations.log`, а хук `post-checkout` предупреждает сразу.

Проверки, ревью и рутинные задачи агентов выполняются на дешёвых моделях
(flash-уровень); дорогие модели — только для решений по контракту метода.

<!-- math-coding:begin -->
## math-coding in this project

v7 makes evidence risk-scaled, portable, and useful for development

39 claim(s).

```sh
mathc run
```

Every verb: mathc help mathc init mathc goal mathc add mathc run mathc map mathc next mathc context mathc waive mathc record mathc install mathc doctor mathc compact mathc adopt mathc import-adr mathc import-junit mathc authorize mathc approve mathc re-evaluate mathc review-source mathc review-decision mathc migrate mathc mcp mathc archive mathc bundle mathc amend mathc dormant mathc activate
<!-- math-coding:end -->
