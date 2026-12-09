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

## Что метод не делает

- Math Coding не ищет дубликаты PR и не создаёт внимание ревьюера.
- Он не заменяет CI, SAST/SCA, ревью и тесты.
- Он не доказывает полезность метода; это отдельное внешнее измерение.
