# Лабораторна робота №9. Архітектурна модель системи та метрики якості моделей

**Студент:** Грицай Іван Вікторович, ІПЗ-23-5 · **Предметна область:** Платформа для змагань з програмування (`CodeArena`, див. [lab01](../lab01/lab01_report.md))

## 1. Мета

Сформулювати вимірювані сценарії атрибутів якості для платформи `CodeArena`, порівняти альтернативні архітектурні стилі, зафіксувати вибір у форматі **ADR** (Architecture Decision Record) та описати архітектуру на трьох рівнях **C4-моделі** (Context, Container, Component). Провести кількісну оцінку побудованих у ЛР 2–6 і ЛР 9 моделей за метриками **Чідамбера–Кемерера (CK)**, цикломатичною складністю **Маккейба `V(G)`** та метриками стабільності модулів **Мартіна (`Ca`, `Ce`, `I`, ADP, SDP)** і сформулювати обґрунтовані пропозиції з покращення моделей.

## 2. Контекст проєкту та сценарії атрибутів якості

### 2.1. Контекст проєкту

Платформа `CodeArena` розробляється як дипломний і стартовий університетський продукт для проведення локальних і міжфакультетських змагань із програмування (до 300 одночасних учасників у пікові 15 хвилин перед завершенням 5-годинного раунду, пік — до 60 подач розв'язків за хвилину). Над системою працює невелика команда з **2 розробників** (full-stack + інфраструктура), які одночасно відповідають за супровід. Бюджет на хмарну інфраструктуру обмежений: основна платформа розгортається на одному виділеному VPS (`AppCluster` + керована БД PostgreSQL), а виконання недовіреного коду учасників обов'язково винесено на окремий ізольований вузол (`SandboxRunner`) без мережевого доступу до БД.

### 2.2. Сценарії атрибутів якості

| № | Атрибут | Джерело | Подразник | Артефакт | Середовище | Відповідь | Міра відповіді |
|---|---|---|---|---|---|---|---|
| **С1** | **Безпека (ізоляція)** | Учасник контесту | Надсилає шкідливий код (спроба мережевого доступу, fork-bomb або читання БД) | Підсистема перевірки (`JudgeWorker` + `SandboxRunner`) | Активний раунд (`Running`) | Код запускається в ізольованому контейнері без мережі та жорстким cgroups/nsjail-лімітом; основний сервер і БД недосяжні | `0` витоків даних або переривань роботи `Core API`; примусове завершення процесу `≤ timeLimitMs + 200 мс` |
| **С2** | **Продуктивність і масштабованість** | 300 учасників одночасно | Надсилають 60 розв'язків/хв та оновлюють таблицю результатів перед заморозкою | `Core API`, `JudgeQueue`, `JudgeWorker` | Пікове навантаження раунду | Запит подачі приймається асинхронно в `JudgeQueue`; таблиця читається з Redis-кешу; перевірка масштабується воркерами | Час відповіді API подачі й таблиці `≤ 500 мс` (95-й перцентиль); обробка черги `≤ 15 с` на сабміт |
| **С3** | **Модифікованість** | Організатор / команда розробки | Запит додати новий формат оцінювання (наприклад, часткові бали IOI з підзадачами) або правило антиплагіату | Модулі `Core API` | Звичайна розробка | Зміни локалізуються в межах одного доменного модуля (`ContestModule` або `FairnessModule`) без правок в інших модулях | `≤ 2` робочі дні; змінено файли лише `1` доменного модуля (плюс тести) |
| **С4** | **Розгортуваність і вартість** | Розробник | Випуск нової версії перед початком раунду | Платформа `CodeArena` | Планове оновлення | Автоматизоване розгортання через єдиний CI/CD-конвеєр Docker Compose | Час викатки `≤ 15 хв`; інфраструктура обмежена `2` вузлами (основний VPS + ізольований Sandbox) і `1` БД |

## 3. Порівняння альтернатив та запис архітектурного рішення (ADR)

### 3.1. Порівняння архітектурних стилів

| Альтернатива | С1 Безпека (ізоляція) | С2 Продуктивність у пік | С3 Модифікованість | С4 Розгортуваність і вартість |
|---|---|---|---|---|
| **А1. Класичний шаруватий моноліт** (включно з компіляцією на тому ж сервері) | **−** виконання недовіреного коду на одному хості з БД та API створює критичний ризик | **−** важка компіляція блокує CPU/RAM веб-API під час піку подач | **−** доменна логіка розмазана по технічних шарах (`controllers`/`services`/`models`) | **+** мінімальна інфраструктура (1 сервер, 1 артефакт) |
| **А2. Модульний моноліт `Core API` + асинхронний `JudgeWorker` та ізольований `SandboxRunner`** | **+** `SandboxRunner` фізично ізольований за `gRPC / mTLS` і не має доступу до БД | **+** асинхронна черга `JudgeQueue` згладжує піки; воркери й пісочниця масштабуються окремо від API | **+** 5 ізольованих TypeScript-модулів із чіткими залежностями та окремими схемами БД | **+** єдиний артефакт `Core API`, 1 БД PostgreSQL, простий CI/CD для 2 розробників |
| **А3. Повні мікросервіси** (окремі сервіси й БД для Identity, Contest, Submission, Fairness + Kafka + API Gateway) | **+** повна ізоляція `SandboxRunner` та сервісів | **+** незалежне масштабування кожного сервісу, але додаткова мережева затримка | **+** незалежні релізи окремих доменів | **−** 5+ сервісів, 4 БД, брокер, розподілені транзакції та трасування — надмірна вартість і складність для 2 розробників |

### 3.2. Запис архітектурного рішення (ADR-001)

> **ADR-001. Гібридна архітектура `CodeArena`: модульний моноліт `Core API` з окремим асинхронним воркером перевірки**
>
> **Статус:** прийнято.
>
> **Контекст:** див. розділ 2.1. Команда складається з 2 розробників, бюджет обмежений, але предметна область вимагає жорсткої ізоляції виконання недовіреного коду (С1) та витримування пікових сплесків подач без блокування API (С2) за простого розгортання (С4).
>
> **Розглянуті варіанти:** А1 — класичний шаруватий моноліт; А2 — модульний моноліт `Core API` + асинхронний `JudgeWorker` + зовнішній `SandboxRunner`; А3 — повна мікросервісна архітектура.
>
> **Рішення:** обрано **А2**. Бізнес-логіку платформи об'єднано в один розгортуваний контейнер **Core API** (`Node.js 22 / Express / TypeScript`), структурований на 5 модулів із суворими межами (`FairnessModule`, `SubmissionModule`, `ContestModule`, `IdentityModule`, `SharedKernel`), кожен зі своєю логічною схемою в одній БД PostgreSQL 16. Важкі асинхронні операції перевірки коду винесено в окремий контейнер **JudgeWorker** через брокер **JudgeQueue** (`Redis 7 / BullMQ`), який взаємодіє з ізольованим кластером **SandboxRunner** по `gRPC / mTLS`. Роль окремого `ApiGateway` з ЛР 3 поглинуто зворотним проксі Nginx і вбудованим middleware `Core API` (JWT, rate limit).
>
> **Наслідки:**
> - *Позитивні:* (1) гарантується фізична ізоляція виконання коду без доступу до БД (С1) і буферизація пікового навантаження чергою (С2); (2) один основний бекенд-артефакт і одна БД забезпечують деплой за `≤ 15 хв` силами 2 розробників (С4); (3) чіткі модульні межі та ациклічні залежності локалізують зміни (С3) і дозволяють у майбутньому винести будь-який модуль у мікросервіс без переписування доменної логіки.
> - *Негативні:* (1) відмова процесу `Core API` тимчасово зупиняє і подачу розв'язків, і перегляд таблиці до автоматичного перезапуску контейнера; (2) неможливо незалежно масштабувати `ContestModule` (читання таблиць) окремо від `FairnessModule` без розщеплення моноліту; (3) межі TypeScript-модулів не ізольовані фізично на рівні мережі, тому для запобігання циклічним імпортам потрібні автоматичні перевірки (наприклад, `dependency-cruiser` у CI).
>
> **Умова перегляду:** рішення переглянути на користь А3 (виділення окремих мікросервісів), якщо пікове навантаження перевищить 3 000 одночасних учасників (понад 500 подач/хв) або над платформою працюватимуть 3 і більше незалежні команди розробників.

## 4. Архітектурні діаграми C4-моделі

### 4.1. Діаграма контексту (C4, рівень 1)

Файл: [lab09_c4_context.puml](lab09_c4_context.puml)

```plantuml
@startuml
!include <C4/C4_Context>
title Діаграма контексту (C4, рівень 1): платформа змагань з програмування CodeArena
LAYOUT_TOP_DOWN()
HIDE_STEREOTYPE()

Person(guest, "Guest / User", "Переглядає публічні контести й таблиці, реєструється на раунди")
Person(participant, "Participant", "Подає розв'язки, переглядає вердикти, ставить уточнення та подає апеляції")
Person(setter, "ProblemSetter", "Створює контести, керує задачами й тестами, відповідає на уточнення, запускає Rejudge")
Person(moderator, "Moderator", "Перевіряє звіти антиплагіату, розглядає апеляції та дискваліфікує порушників")

System(codearena, "CodeArena", "Вебплатформа для проведення алгоритмічних змагань (ICPC/IOI) з таблицею результатів, апеляціями й аудитом")

System_Ext(sandbox, "SandboxRunner", "Ізольований кластер Docker/nsjail для компіляції та прогону коду учасників із лімітами CPU/RAM")
System_Ext(plagiarism, "PlagiarismEngine", "Зовнішній сервіс токенізації та AST-аналізу схожості вихідного коду")

Rel(guest, codearena, "Переглядає розклад, архів і реєструється", "HTTPS")
Rel(participant, codearena, "Надсилає розв'язки й відстежує вердикти", "HTTPS / SSE")
Rel(setter, codearena, "Готує контести, оновлює тести та розглядає технічні апеляції", "HTTPS")
Rel(moderator, codearena, "Перевіряє підозрілі пари та застосовує дискваліфікації", "HTTPS")
Rel(codearena, sandbox, "Передає код, тести та ліміти; отримує метрики прогонів", "gRPC / mTLS")
Rel(codearena, plagiarism, "Надсилає пакети прийнятих розв'язків і отримує звіти", "HTTPS / REST")

skinparam legendFontColor #222222
skinparam legendBackgroundColor #FAFAFA
skinparam legendBorderColor #BBBBBB
legend right
  |<#08427B>   | особа (користувач) |
  |<#1168BD>   | програмна система CodeArena |
  |<#999999>   | зовнішня система |
endlegend
@enduml
```

*Пояснення:* відображає `CodeArena` як єдину програмну систему в оточенні 4 груп користувачів (`Guest / User`, `Participant`, `ProblemSetter`, `Moderator`) та 2 зовнішніх систем (`SandboxRunner`, `PlagiarismEngine`), повністю узгоджених з акторами ЛР 1.

### 4.2. Діаграма контейнерів (C4, рівень 2)

Файл: [lab09_c4_containers.puml](lab09_c4_containers.puml)

```plantuml
@startuml
!include <C4/C4_Container>
title Діаграма контейнерів (C4, рівень 2): модульний моноліт Core API та асинхронний воркер CodeArena
LAYOUT_TOP_DOWN()
HIDE_STEREOTYPE()

Person(guest, "Guest / User", "Перегляд архіву й реєстрація")
Person(participant, "Participant", "Подача розв'язків, апеляції, уточнення")
Person(setter, "ProblemSetter", "Підготовка контестів, тестів і Rejudge")
Person(moderator, "Moderator", "Антиплагіат, аудит і дискваліфікація")

Boundary(codearena, "CodeArena", "програмна система") {
  Container(webClient, "WebClient", "React, TypeScript, SPA", "Інтерфейс учасника, кабінет жюрі та панель модерації; роздається через Nginx")
  Container(coreApi, "Core API", "Node.js 22, Express, TypeScript (модульний моноліт)", "Модулі Identity, Contest, Submission, Fairness, SharedKernel; JWT, rate limit, REST API та SSE-сповіщення")
  Container(judgeQueue, "JudgeQueue", "Redis 7, BullMQ", "Асинхронна черга завдань перевірки, Rejudge та кеш публічної таблиці результатів")
  Container(judgeWorker, "JudgeWorker", "Node.js 22, TypeScript (JudgeOrchestrator)", "Забирає завдання з черги, оркеструє прогін тестів, паузи Suspended та передачу результатів")
  ContainerDb(mainDb, "MainDatabase", "PostgreSQL 16", "Окремі логічні схеми для модулів: користувачі, контести, тести, розв'язки, апеляції та аудит-лог")
}

System_Ext(sandbox, "SandboxRunner", "Ізольований кластер Docker/nsjail для компіляції та виконання коду")
System_Ext(plagiarism, "PlagiarismEngine", "Зовнішній сервіс AST-аналізу схожості коду")

Rel(guest, webClient, "Користується", "HTTPS")
Rel(participant, webClient, "Користується", "HTTPS")
Rel(setter, webClient, "Користується", "HTTPS")
Rel(moderator, webClient, "Користується", "HTTPS")

Rel(webClient, coreApi, "Викликає REST API та підписується на вердикти", "HTTPS / JSON, SSE")
Rel(coreApi, mainDb, "Читає та записує доменні сутності", "TCP / PostgreSQL SSL")
Rel(coreApi, judgeQueue, "Ставить завдання перевірки та кешує таблицю", "TCP / Redis")
Rel(judgeWorker, judgeQueue, "Споживає завдання з черги", "TCP / Redis")
Rel(judgeWorker, coreApi, "Отримує TestCase/ліміти та фіксує вердикти", "HTTP/2 / Internal REST")
Rel(judgeWorker, sandbox, "Компілює й запускає код на тестах", "gRPC / mTLS")
Rel(coreApi, plagiarism, "Ініціює аналіз і передає фідбек модерації", "HTTPS / REST")

skinparam legendFontColor #222222
skinparam legendBackgroundColor #FAFAFA
skinparam legendBorderColor #BBBBBB
legend right
  |<#08427B>   | особа (користувач) |
  |<#438DD5>   | контейнер |
  |<#999999>   | зовнішня система |
  | - - - | межа програмної системи |
endlegend
@enduml
```

*Пояснення:* розкриває 5 контейнерів системи (`WebClient`, `Core API`, `JudgeQueue`, `JudgeWorker`, `MainDatabase`) із технологіями та протоколами. На схемі явно видно реалізацію С1: до `SandboxRunner` підключається виключно `JudgeWorker` по `gRPC / mTLS`, тоді як `MainDatabase` доступна лише з `Core API`.

### 4.3. Діаграма компонентів контейнера `Core API` (C4, рівень 3)

Файл: [lab09_c4_components.puml](lab09_c4_components.puml)

```plantuml
@startuml
!include <C4/C4_Component>
title Діаграма компонентів (C4, рівень 3): модулі контейнера Core API та метрики стабільності
LAYOUT_TOP_DOWN()
HIDE_STEREOTYPE()

Boundary(coreApi, "Core API (модульний моноліт)", "контейнер") {
  Component(fairness, "FairnessModule", "TypeScript-модуль", "Appeal, PlagiarismReport, AuditLogEntry; модерація й антиплагіат
Ca = 0, Ce = 4, I = 1,00")
  Component(submission, "SubmissionModule", "TypeScript-модуль", "Submission, TestRunResult; валідація, постановка в JudgeQueue, вердикти
Ca = 1, Ce = 3, I = 0,75")
  Component(contest, "ContestModule", "TypeScript-модуль", "Contest, Problem, TestCase, ScoreboardEntry, Clarification
Ca = 2, Ce = 2, I = 0,50")
  Component(identity, "IdentityModule", "TypeScript-модуль", "User, ProblemSetter, Moderator, Competitor, Participant, Team; JWT
Ca = 3, Ce = 1, I = 0,25")
  Component(shared, "SharedKernel", "TypeScript-модуль", "Auditable, перелічення статусів, типи ідентифікаторів, базові події
Ca = 4, Ce = 0, I = 0,00")
}

Rel(fairness, submission, "Перевіряє статус і дискваліфікує розв'язок")
Rel(fairness, contest, "Виключає сабміт або конкурсанта зі ScoreboardEntry")
Rel(fairness, identity, "Перевіряє права Moderator і ProblemSetter")
Rel(fairness, shared, "Використовує Auditable і статуси")

Rel(submission, contest, "Перевіряє вікно, ліміти та оновлює ScoreboardEntry")
Rel(submission, identity, "Перевіряє Participant і Team")
Rel(submission, shared, "Використовує Auditable і статуси")

Rel(contest, identity, "Перевіряє ProblemSetter і Competitor")
Rel(contest, shared, "Використовує Auditable і статуси")

Rel(identity, shared, "Використовує ідентифікатори й базові типи")

skinparam legendFontColor #222222
skinparam legendBackgroundColor #FAFAFA
skinparam legendBorderColor #BBBBBB
legend right
  |<#85BBF0>   | компонент (модуль) |
  | - - - | межа контейнера |
  | Ca | доцентрові залежності (хто залежить від модуля) |
  | Ce | відцентрові залежності (від кого залежить модуль) |
  | I | нестабільність Ce / (Ca + Ce) |
endlegend
@enduml
```

*Пояснення:* деталізує внутрішню модульну структуру `Core API` (5 модулів), де залежності спрямовані строго зверху вниз — від менш стабільних модулів прикладних сценаріїв (`FairnessModule`, `I = 1,00`) до стабільного ядра (`SharedKernel`, `I = 0,00`).

### 4.4. Узгодженість архітектури з ЛР 1 і ЛР 3

| № | Елемент архітектури ЛР 9 | Відповідник у ЛР 1 / ЛР 3 | Зміна та її обґрунтування |
|---|---|---|---|
| 1 | Особи `Guest / User`, `Participant`, `ProblemSetter`, `Moderator` | 5 людських акторів у `lab01_usecase.puml` | Повністю узгоджено; `Guest` і `User` згруповано на рівні контексту в одну особу `Guest / User`, щоб зменшити кількість однотипних стрілок без втрати ролей |
| 2 | Зовнішні системи `SandboxRunner` і `PlagiarismEngine` | Вторинні актори `<<system>>` (ЛР 1) і зовнішні компоненти/вузли (ЛР 3) | Збережено без змін у назвах і протоколах (`gRPC / mTLS`, `HTTPS / REST`) |
| 3 | Контейнер `Core API` із 4 доменними модулями | 4 логічні компоненти (`IdentityService`, `ContestService`, `SubmissionService`, `FairnessService`), вже розміщені в одному `core-api-container` у ЛР 3 | Зафіксовано в ADR-001 як модульний моноліт із окремими схемами в PostgreSQL 16 замість передчасного розбиття на 4 мікросервіси |
| 4 | Вилучення окремого контейнера `ApiGateway` | Компонент `ApiGateway` та артефакт `api-gateway.image` на `EdgeServer` (ЛР 3) | Для модульного моноліту окремий шлюз створює зайву ланку обслуговування (С4): зворотний проксі Nginx роздає SPA і маршрутизує `/api`, а JWT і rate limit виконує middleware `Core API` |
| 5 | Новий модуль `SharedKernel` у `Core API` | Відсутній у ЛР 3 | Виділено інтерфейс `Auditable`, 8 перелічень статусів і базові ідентифікатори, щоб 4 доменні модулі не утворювали циклічних залежностей |
| 6 | Контейнер `JudgeWorker` і брокер `JudgeQueue` | `JudgeOrchestrator` (`judge-worker-container`) і `JudgeQueue` (`redis-queue.image`) у ЛР 3 | Збережено як окремі контейнери для виконання С1 і С2; додатково на `JudgeQueue` (Redis) покладено кешування публічної таблиці результатів |

## 5. Метрики якості моделей (Частина Б)

### 5.1. CK-метрики діаграми класів ЛР 2 (`lab02/lab02_classes.puml`)

**Правила підрахунку (зафіксовано перед обчисленням):**
- **WMC** — кількість методів, явно оголошених у класі або інтерфейсі (вага кожного методу дорівнює `1`).
- **DIT** — кількість кроків узагальнення (`<|--`) від класу до кореня ієрархії; корінь має `DIT = 0`; реалізація інтерфейсу (`<|..`) не враховується.
- **NOC** — кількість безпосередніх підкласів (`<|--`); для інтерфейсу — кількість класів, що його реалізують (`<|..`).
- **CBO** — кількість **різних** доменних класів/інтерфейсів із `lab02_classes.puml`, пов'язаних із цим класом асоціацією, агрегацією, композицією або через тип параметра чи результату методу в **будь-якому напрямку**; узагальнення (`<|--`), реалізація (`<|..`), примітивні типи (`String`, `int`, `double`, `boolean`, `void`, `DateTime`) і перелічення (`enum` із `glossary.md`) не враховуються.

| Сутність (`lab02_classes.puml`) | WMC | DIT | NOC | CBO | З якими класами/інтерфейсами зчеплена |
|---|---:|---:|---:|---:|---|
| `User` | 3 | 0 | 2 | 2 | `AuditLogEntry`, `Participant` |
| `ProblemSetter` | 5 | 1 | 0 | 6 | `Appeal`, `AuditLogEntry`, `Clarification`, `Contest`, `Problem`, `TestCase` |
| `Moderator` | 4 | 1 | 0 | 5 | `Appeal`, `AuditLogEntry`, `PlagiarismReport`, `ScoreboardEntry`, `Submission` |
| `Competitor` *(абстрактний)* | 3 | 0 | 2 | 2 | `Contest`, `ScoreboardEntry` |
| `Participant` | 4 | 1 | 0 | 7 | `Appeal`, `Clarification`, `Contest`, `Problem`, `Submission`, `Team`, `User` |
| `Team` | 4 | 1 | 0 | 3 | `Contest`, `Participant`, `Submission` |
| `Contest` | 6 | 0 | 0 | **8** | `Clarification`, `Competitor`, `Participant`, `Problem`, `ProblemSetter`, `ScoreboardEntry`, `Submission`, `Team` |
| `Problem` | 4 | 0 | 0 | 6 | `Clarification`, `Contest`, `Participant`, `ProblemSetter`, `Submission`, `TestCase` |
| `TestCase` | 2 | 0 | 0 | 3 | `Problem`, `ProblemSetter`, `TestRunResult` |
| `ScoreboardEntry` | **7** | 0 | 0 | 4 | `Competitor`, `Contest`, `Moderator`, `Submission` |
| `Auditable` *(інтерфейс)* | 2 | 0 | **4** | 1 | `AuditLogEntry` |
| `Submission` | **7** | 0 | 0 | **9** | `Appeal`, `Contest`, `Moderator`, `Participant`, `PlagiarismReport`, `Problem`, `ScoreboardEntry`, `Team`, `TestRunResult` |
| `TestRunResult` | 2 | 0 | 0 | 2 | `Submission`, `TestCase` |
| `Appeal` | 5 | 0 | 0 | 4 | `Moderator`, `Participant`, `ProblemSetter`, `Submission` |
| `Clarification` | 2 | 0 | 0 | 4 | `Contest`, `Participant`, `Problem`, `ProblemSetter` |
| `PlagiarismReport` | 5 | 0 | 0 | 2 | `Moderator`, `Submission` |
| `AuditLogEntry` | 2 | 0 | 0 | 4 | `Auditable`, `Moderator`, `ProblemSetter`, `User` |
| **Разом / максимум** | **67 / 7** | **макс. 1** | **макс. 4** | **72 / 9** | **36 унікальних неорієнтованих пар зчеплення (`2 × 36 = 72`)** |

*Перевірка узгодженості підрахунку:* сума `CBO` по всіх 17 сутностях дорівнює `72 = 2 × 36` (27 унікальних структурних зв'язків + 9 додаткових пар через сигнатури методів, наприклад `Moderator`→`Submission`, `Moderator`→`ScoreboardEntry`, `ScoreboardEntry`→`Submission`, `ProblemSetter`→`TestCase`, `Participant`→`Contest`/`Problem`), що підтверджує симетричність і точність підрахунку.

### 5.2. Метрика RFC за діаграмами послідовності ЛР 6

| Клас / компонент (ЛР 6) | Власні методи (M) | Різні методи інших класів, які він викликає (R) | RFC = M + R |
|---|---|---|---:|
| `JudgeOrchestrator` *(Сценарій А)* | `enqueueSubmission`, `loadTestCasesAndChecker` — **2** | `Submission.{startEvaluation, compilationSucceeded, suspendEvaluation, resumeEvaluation, reportResourceUsage, testExecuted, checkPassed, applyVerdict}` (8), `SandboxRun.{<<create>>, <<destroy>>}` (2), `SandboxRunner.{compile, executeTest, checkOutput}` (3), `SubmissionService.evaluationCompleted` (1) — **14** | **16** |
| `FairnessService` *(Сценарій Б)* | `inspectPlagiarismReport` — **1** | `PlagiarismReport.{exceedsThreshold, confirmViolation, markCleared}` (3), `Submission.{getStatus, disqualify}` (2), `ScoreboardEntry.excludeSubmission` (1), `Participant.notifyDisqualification` (1), `PlagiarismEngine.recordModerationFeedback` (1) — **8** | **9** |
| `SubmissionService` *(Сценарій А)* | `submitSolution`, `evaluationCompleted` — **2** | `Submission.validateConstraints` (1), `JudgeOrchestrator.enqueueSubmission` (1), `Participant.notifyVerdict` (1) — **3** | **5** |

**Інтерпретація CK та RFC:**
- Значення `DIT ≤ 1` і `NOC ≤ 4` свідчать про пласку, передбачувану ієрархію спадкування без ризику крихкого базового класу.
- Найвище зчеплення зосереджене в `Submission` (`CBO = 9`, `WMC = 7`) і `Contest` (`CBO = 8`, `WMC = 6`) — це «центри тяжіння» предметної області. Підвищене зчеплення акторних класів `Participant` (`CBO = 7`), `ProblemSetter` (`CBO = 6`) і `Moderator` (`CBO = 5`) пояснюється тим, що в ЛР 2 методи оркестрації сценаріїв (`submitSolution`, `disqualifySubmission`, `updateProblemTests`) були оголошені прямо на акторах, тоді як у ЛР 3/6/9 їх передано сервісним модулям.
- Найвищий відгук має `JudgeOrchestrator` (`RFC = 16`), причому 14 із 16 викликів — зовнішні. Це кількісно підтверджує правильність рішення ADR-001 винести його в окремий контейнер `JudgeWorker`.

### 5.3. Цикломатична складність поведінкових діаграм (`V(G)`)

#### 1. Діаграма діяльності ЛР 4 (`lab04/lab04_activity.puml`)

Подамо діаграму як орієнтований граф керування (CFG) з єдиним початковим вузлом (`Start`) і єдиним об'єднаним термінальним вузлом (`Final`, до якого входять обидва `stop` — гілка помилки валідації та успішне завершення):
- **Кількість вершин `N = 37`:** `Start` (1), `Final` (1), 24 дії/сигнали/події, вузли `Fork` і `Join` (2), 5 вузлів рішення (`Вікно та обмеження валідні?`, `Компіляція успішна?`, `Є ще тести і поточний тест пройдено?`, `Усі тести пройдено?`, `Таблиця не заморожена?`) та 4 вузли злиття (`M_loop`, `M4`, `M2`, `M5`).
- **Кількість ребер (потоків) `E = 42`**, кількість компонент зв'язності `P = 1`.

| Спосіб обчислення | Формула та підстановка | V(G) |
|---|---|---:|
| За графом (`E − N + 2P`) | `42 − 37 + 2 · 1` | **7** |
| За вузлами вибору (`d + 1`) | 5 бінарних вузлів рішення (4 `if` + 1 цикл `repeat while`) + 1 | **6** |

*Пояснення розбіжності (`7` проти `6`):* додаткову одиницю у формулі `E − N + 2P` дає пара `fork` / `end fork` (паралельне завантаження `TestCase` у `CodeArena` і компіляція в `SandboxRunner`). Оскільки обидві паралельні гілки виконуються завжди, для покриття **логічних** гілок сценарію `UC07` базовим мінімумом є **6 тест-кейсів** (помилка валідації; помилка компіляції; 1 тест `Accepted` без заморозки; кілька тестів `Accepted`; провал тесту `Rejected`; оновлення у стані `Frozen`), а значення **7** нагадує про необхідність окремо перевірити синхронізацію різних порядків завершення гілок `fork`.

#### 2. Діаграма станів `Submission` ЛР 5 (`lab05/lab05_state.puml`)

Перед підрахунком розгортаємо складений стан `Evaluating` і псевдостан неглибокої історії `Evaluating[H]` у плоский граф:
- перехід із межі `Evaluating --> Suspended` розгортається у 3 переходи (`Compiling`, `RunningTests`, `CheckingOutput` → `Suspended`);
- перехід повернення `Suspended --> Evaluating[H]` розгортається у 3 переходи (`Suspended` → `Compiling`, `RunningTests`, `CheckingOutput` залежно від `savedSubstate`);
- внутрішній перехід `reportResourceUsage(...)` не змінює стан і не формує нового ребра між станами.

Отримуємо **11 вершин** (`[*] початковий`, 9 простих станів `Queued`, `Compiling`, `RunningTests`, `CheckingOutput`, `Suspended`, `Accepted`, `Rejected`, `Rejudging`, `Disqualified` та `[*] кінцевий`) і **24 переходи** (`E = 24`, `N = 11`, `P = 1`).

| Спосіб обчислення | Формула та підстановка | V(G) |
|---|---|---:|
| За графом (`E − N + 2P`) | `24 − 11 + 2 · 1` | **15** |
| За виходами вершин (`Σ(k − 1) + 1`) | `Compiling` (3→2) + `RunningTests` (3→2) + `CheckingOutput` (4→3) + `Suspended` (3→2) + `Accepted` (3→2) + `Rejected` (3→2) + `Disqualified` (2→1) = `14`; `14 + 1` | **15** |

Обидва способи дають однакове значення **`V(G) = 15`**: саме стільки лінійно незалежних шляхів потрібно для базового покриття розгорнутого автомата станів `Submission` (включно з усіма 3 точками призупинення/відновлення через `Evaluating[H]`). Ця оцінка буде використана під час проєктування тестів у ЛР 10.

### 5.4. Метрики стабільності модулів `Core API` (`Ca`, `Ce`, `I`) та перевірка ADP і SDP

| Модуль (`lab09_c4_components.puml`) | Ca (хто залежить) | Ce (від кого залежить) | `I = Ce / (Ca + Ce)` |
|---|---:|---:|---:|
| `FairnessModule` | 0 | 4 (`Submission`, `Contest`, `Identity`, `SharedKernel`) | **1,00** |
| `SubmissionModule` | 1 (`Fairness`) | 3 (`Contest`, `Identity`, `SharedKernel`) | **0,75** |
| `ContestModule` | 2 (`Fairness`, `Submission`) | 2 (`Identity`, `SharedKernel`) | **0,50** |
| `IdentityModule` | 3 (`Fairness`, `Submission`, `Contest`) | 1 (`SharedKernel`) | **0,25** |
| `SharedKernel` | 4 (`Fairness`, `Submission`, `Contest`, `Identity`) | 0 | **0,00** |

- **Перевірка ADP (ациклічність):** граф залежностей модулів є строгим DAG (орієнтованим ациклічним графом) — жодного циклу немає. Виділення `SharedKernel` для `Auditable` і перелічень статусів та винесення `JudgeOrchestrator` в окремий контейнер `JudgeWorker` усунуло потенційний цикл `SubmissionModule ↔ ContestModule`.
- **Перевірка SDP (стабільні залежності):** усі 10 залежностей спрямовані строго у бік зменшення нестабільності: `1,00 → 0,75 → 0,50 → 0,25 → 0,00`. Порушень SDP немає. Значення `I = 1,00` у `FairnessModule` не є вадою — цей модуль знаходиться на верхньому прикладному рівні, тож зміни правил антиплагіату (С3) не зачіпають жодного іншого модуля. Натомість `SharedKernel` (`I = 0,00`, `Ca = 4`) має залишатися мінімальним і майже незмінним.

### 5.5. Пропозиції з покращення моделей та оцінка метрик після зміни

| № | Пропозиція | На якій метриці ґрунтується | Очікуваний ефект |
|---|---|---|---|
| **П1** | Перенести методи оркестрації (`disqualifySubmission`, `disqualifyCompetitor`, `reviewAppeal`) із доменного класу `Moderator` до сервісного класу `FairnessService` (який уже працює в ЛР 6 Б) | `CBO(Submission) = 9`, `CBO(Moderator) = 5` (3 зі зв'язків виникають лише через сигнатури методів) | Розвантаження центрального класу `Submission` і відокремлення доменної сутності ролі від сервісної логіки |
| **П2** | Виділити переходи станів і контрольні точки `Submission` (`Evaluating[H]`, `suspendCount`) у виділений клас-контролер станів `SubmissionStateMachine` або сервіс `JudgeOrchestrator` | `WMC(Submission) = 7` у ЛР 2 зросте до `14` після додавання подій ЛР 5–6; `V(G) = 15` у ЛР 5 і `RFC(JudgeOrchestrator) = 16` у ЛР 6 | Стримування росту `WMC` доменної сутності `Submission` та простіше юніт-тестування переходів (ЛР 10) |
| **П3** | Замінити на `Submission` окремі зв'язки з `Participant` і `Team` єдиним поліморфним зв'язком `author: Competitor` (у межах `Contest`) або закріпити залежності модулів через `dependency-cruiser` у CI | `CBO(Submission) = 9` (максимум у моделі) і ризик розмивання меж у моноліті (`SharedKernel Ca = 4`) | Зменшення `CBO(Submission)` та автоматичний захист ADP і SDP під час збірки |

**Оцінка метрик після реалізації пропозиції П1:**
Якщо перенести методи `disqualifySubmission(Submission, String): AuditLogEntry`, `disqualifyCompetitor(ScoreboardEntry, String): AuditLogEntry` та `reviewAppeal(Appeal, boolean, String): AuditLogEntry` із класу `Moderator` до `FairnessService`:
- `WMC(Moderator)` зменшується з **4** до **1** (залишається лише профільна перевірка або геттер порогу, а операції модерації делегуються сервісу);
- `CBO(Moderator)` зменшується з **5** до **2** (зникають сигнатурні зчеплення з `Submission`, `ScoreboardEntry` та `AuditLogEntry`; лишаються прямі асоціації з `Appeal` і `PlagiarismReport`);
- `CBO(Submission)` зменшується з **9** до **8**, `CBO(ScoreboardEntry)` — з **4** до **3**, `CBO(AuditLogEntry)` — з **4** до **3**;
- натомість з'являється сервісний клас `FairnessService` із `WMC = 4` та `CBO = 5` (`Moderator`, `PlagiarismReport`, `Submission`, `ScoreboardEntry`, `AuditLogEntry`). Це підтверджує архітектурний компроміс: сумарна складність не зникає, але концентрується в нестабільному прикладному модулі (`FairnessModule`, `I = 1,00`), розвантажуючи центральні доменні сутності `Submission` і `ScoreboardEntry`.

## 6. Протокол використання ШІ

**Що запитувалося в ШІ:** запропонувати альтернативні архітектурні стилі для `CodeArena`, перекласти обраний варіант модульного моноліту в синтаксис C4-PlantUML та перевірити підрахунок CK-метрик і `V(G)` за кодом попередніх діаграм.

**Які дефекти виявлено в пропозиціях ШІ та як їх виправлено:**

| Дефект у пропозиції ШІ | Категорія помилки | Як виправлено |
|---|---|---|
| Запропонував повну мікросервісну архітектуру (5 сервісів + 4 БД + Kafka) без урахування команди з 2 розробників і бюджету | Шаблонний вибір стилю без прив'язки до контексту | Зафіксовано реальний контекст у розділі 2.1 і обґрунтовано гібридний варіант А2 (модульний моноліт `Core API` + асинхронний `JudgeWorker`) у ADR-001 |
| При підрахунку `CBO` пропустив 9 непрямих зчеплень через типи параметрів і результатів методів (наприклад, `ScoreboardEntry.recalculate(List<Submission>)` і `Moderator.disqualifySubmission(Submission)`) | Порушення правила підрахунку CBO | Проведено повний ручний та скриптовий перерахунок усіх 17 сутностей із перевіркою симетрії `ΣCBO = 72 = 2 × 36` |
| Для `lab04_activity.puml` порахував `E − N + 2P` із двома окремими вершинами `stop` без зведення до єдиного виходу, отримавши занижене значення `6` замість `7` | Помилка застосування формули Маккейба для графа з кількома виходами | Об'єднано обидва `stop` в один термінальний вузол `Final` (`N = 37`, `E = 42`, `V(G) = 7`) і пояснено різницю з `d + 1 = 6` через `fork`/`end fork` |
| При підрахунку `V(G)` для ЛР 5 не розгорнув перехід із межі `Evaluating --> Suspended` і повернення `Suspended --> Evaluating[H]` | Некоректна оцінка складності складеного стану з історією | Розгорнуто `Evaluating` і `[H]` у плоский граф (`N = 11`, `E = 24`, `V(G) = 15`) зі збігом обох формул |

## 7. Висновки

У межах Лабораторної роботи №9 обґрунтовано архітектурний стиль платформи `CodeArena` (ADR-001): для команди з 2 розробників та жорстких вимог ізоляції коду обрано **модульний моноліт `Core API` із виділеним асинхронним `JudgeWorker`, чергою `JudgeQueue` та ізольованим кластером `SandboxRunner`**. Архітектуру описано трьома C4-діаграмами (`lab09_c4_context.puml`, `lab09_c4_containers.puml`, `lab09_c4_components.puml`) та узгоджено з ЛР 1 і ЛР 3 (зокрема вилучено надлишковий `ApiGateway` та виділено `SharedKernel`).

Кількісний аналіз метрик дозволив отримати конкретні інженерні висновки: `Submission` (`CBO = 9`, `WMC = 7`) і `Contest` (`CBO = 8`) є найчутливішими точками змін доменної моделі; `JudgeOrchestrator` має найвищий відгук (`RFC = 16`), що підтверджує доцільність його винесення в окремий контейнер; внутрішні модулі `Core API` повністю задовольняють принципи ADP та SDP (`I` монотонно спадає від `1,00` до `0,00`); а обчислені значення цикломатичної складності (`V(G) = 6/7` для діаграми діяльності ЛР 4 і `V(G) = 15` для розгорнутої діаграми станів `Submission` ЛР 5) задають точний мінімум тестових сценаріїв для Лабораторної роботи №10.
