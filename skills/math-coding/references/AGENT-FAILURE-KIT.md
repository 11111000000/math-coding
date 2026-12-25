# Claim-кит для агентских PR

Этот документ связывает частые отказы агентской работы с claim'ами Math Coding.
Он не заменяет методологию и не добавляет новую модель: он даёт готовые
шаблоны для тех случаев, где «похоже работает» недостаточно.

## Как использовать

1. Найдите класс отказа, ближайший к задаче.
2. Скопируйте шаблон claim'а и подставьте реальные пути и команды.
3. Обязательно задайте `--risks`: карта должна отвечать, какой индустриальный
   вызов закрывает утверждение.
4. Не добавляйте claim ради количества. Если проверка не меняет решение, она
   не нужна.

## Ложное завершение

Агент говорит «готово», но независимого наблюдения нет.

```sh
mathc add false-done "the changed subject passes its declared verifier" \
  src/ "the verifier accepts a broken subject" fact \
  --requirement "verifier:make check" \
  --control "scripts/control-library.sh break-string src/subject.txt" \
  --risk high --risks false-success,evidence
```

Слабое место: verifier может проверять не то, что объявлено. Если проверка
формальна, а предмет сложный, добавьте второй control, который ломает соседнее
свойство и обязан остаться невидимым для этой проверки.

## Театр принятия

Первый зелёный после подключения выглядит как «метод принят», хотя
обязательства ещё нет: цель задал агент, а не человек; черновики импорта
копятся неактивными; claims добавлены ради количества и проверяют
тривиальное. Метод ограничивает эту ловушку структурно — `Holds` без
control недостижим, `init` не создаёт активных claims, карта без цели
говорит «область пуста», — но структура не заменяет проверку первого
прогона человеком.

```sh
mathc add adoption-honest "the first green map carries only claims a human declared" \
  spec.json "an agent-generated claim reaches holds without a human goal" fact \
  --requirement "verifier:sh scripts/check-claimed-decisions.sh" \
  --control "scripts/control-library.sh add-agent-claim spec.json" \
  --risk high --risks adoption,human-boundary
```

Перед принятием первого зелёного проверьте три вещи: цель и владелец заданы
человеком (не агентом); у каждого машинного claim есть control, и карта
различает `Holds` и `Observed`; черновики `import-adr` либо активированы
осознанно, либо видны как неактивные — они не «почти принято», они не
приняты вообще.

## CI и интеграция

Изменение проходит локально, но ломает сборку, тесты или workflow проекта.

```sh
mathc add ci-survives "the project still passes its declared CI gate" \
  .github/,test/ "the CI gate no longer runs the declared checks" fact \
  --requirement "verifier:sh test/ci_contract.sh" \
  --control "scripts/control-library.sh weaken-ci .github/workflows/ci.yml" \
  --risk high --risks integration,delivery
```

В CI запускайте только изменившиеся связи:

```sh
mathc run --changed
mathc map --json
```

## Дубликаты и выход за scope

Агент повторяет существующую работу или правит файлы вне задачи.

```sh
mathc add scope-holds "the change stays inside the declared scope" \
  src/ "the subject changes outside the declared scope" fact \
  --requirement "verifier:sh test/scope_guard.sh" \
  --control "scripts/control-library.sh add-outside-scope ." \
  --risk high --risks coordination,scope
```

Перед созданием claim'а найдите существующую работу: issue, PR, ветку и
последние коммиты. Math Coding не делает этого автоматически.

## Поддерживаемость

Решение работает, но дублирует код или резко усложняет существующий путь.

```sh
mathc add no-duplication "the change does not duplicate an existing block" \
  src/ "a duplicated block replaces reuse" fact \
  --requirement "verifier:sh test/no_duplication.sh" \
  --control "scripts/control-library.sh duplicate-block src/subject.txt" \
  --risk medium --risks maintainability
```

Используйте существующие инструменты проекта: линтер, детектор дубликатов,
проверку сложности. Не пишите свой парсер.

## Безопасность и зависимости

Код ссылается на несуществующий пакет или вводит известную уязвимость.

```sh
mathc add dependency-real "every declared dependency exists in the lock file" \
  package-lock.json "a hallucinated or unresolved dependency enters the build" fact \
  --requirement "verifier:nix flake check" \
  --control "scripts/control-library.sh add-fake-dependency requirements.txt" \
  --risk high --risks security,supply-chain
```

Для безопасности используйте SCA/SAST, а не `grep`.

## Handoff

Следующий исполнитель не понимает, что уже проверено и что делать дальше.

```sh
mathc add handoff-clear "the map names the next action and uncovered paths" \
  . "the map hides the next action or an uncovered path" fact \
  --requirement "verifier:mathc next" \
  --control "scripts/control-library.sh drop-handoff docs/STATUS.md" \
  --risk medium --risks handoff,coordination
```

Пакет передачи:

```sh
mathc bundle mathc-evidence.json
```

В ветке используйте `bundle --merge`, а не замену всей спецификации.
После слияния ветки верните её evidence в дерево линии: `mathc bundle FILE
--merge` в checkout линии. Без этого карта линии читает `unknown`, а её
`mathc run --changed` вырождается в полный прогон.

## Что метод не делает

- Math Coding не ищет дубликаты PR и не создаёт внимание ревьюера.
- Он не заменяет CI, SAST/SCA, ревью и тесты.
- Он не доказывает полезность метода; это отдельное внешнее измерение.

## Исполняемые preflight-шаблоны

В репозитории math-coding есть два шаблона verifier'ов. Скопируйте их в проект
и подставьте путь к базовой ветке:

```sh
scripts/scope-guard.sh --root . --base origin/main
```

Guard читает активные claim scopes из `spec.json`, сравнивает их с изменёнными
и untracked путями и отклоняет путь вне задачи. Отрицательный контроль:

```sh
scripts/control-library.sh add-outside-scope .
```

Перед созданием PR проверьте дубликаты:

```sh
git diff --name-only origin/main...HEAD > .math/v7/changed-paths.txt
scripts/duplicate-pr-guard.sh \
  --repo OWNER/REPOSITORY \
  --title "the task title" \
  --changed .math/v7/changed-paths.txt
```

Guard предупреждает об одном общем файле и блокирует точное совпадение заголовка
или три общих файла. Он не заменяет решение человека: похожая работа может быть
разными задачами.

## Рецепты maintainability и security

Используйте проверку, которая уже существует в экосистеме проекта, и сделайте
её verifier'ом. Примеры границ:

- дубликаты: `jscpd`, `simian`, встроенный детект платформы;
- сложность: `radon`, `lint complexity`, `cargo clippy -- -W clippy::cognitive_complexity`;
- SAST: встроенный security scanner платформы, Semgrep, CodeQL;
- SCA и supply chain: `npm audit --omit=dev`, `cargo audit`, `osv-scanner`,
  проверку lockfile и отсутствие незакреплённых зависимостей.

Control должен ломать именно класс риска: добавьте дублирующий блок, повысьте
сложность функции, введите уязвимый шаблон или поддельный пакет. Если
инструмент реагирует на постороннюю причину, такой verifier не даёт `Holds`.
