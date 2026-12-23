# 捐血记录「回报问题」：三边共用格式

ADMIN WEB 第 48 ③ 项 ＋ USER APP 第 3 项。网页、捐血者 App、管理员 App 都照这份写。规则已写进 `firebase/firestore.rules`，测试在 `firebase/tests/firestore-rules.test.mjs` 最后一段（可当写入范例）。要改格式先改这里，并通知另外两边。

## 资料：`donationReports/{recordId}`

文件 id = 捐血记录 id，所以一笔记录同时只会有一个未解决的回报。

| 栏位 | 类型 | 谁写 | 说明 |
|---|---|---|---|
| `recordId`, `userId` | string | 捐血者 | 记录 id、捐血者 uid |
| `message` | string | 捐血者 | 1–500 字 |
| `status` | string | 两边 | `submitted` → `processing` → `more_time`（可多次）→ `resolved` |
| `submittedAt` | timestamp | 捐血者 | 必须是 `serverTimestamp()` |
| `dueAt` | timestamp | 两边 | 预计回复日期，见下面 |
| `log` | array | 两边 | 每一步加一行 `{kind, text, at, dueAt?, outcome?}`，旧的行不能改。`at` 用 `Timestamp.now()`（阵列里不能放 serverTimestamp） |
| `delayReason` | string | 网页 | `more_time` 的原因 |
| `outcome` | string | 网页 | `corrected`（已更正）/ `confirmed`（确认无误） |
| `reply` | string | 网页 | 给捐血者的回复 |
| `resolvedAt`, `handledAt` | timestamp | 网页 | |
| `handledBy`, `assignedTo` | string | 网页 | 管理员 uid，捐血者 App 不显示 |
| `logId` | string | 网页 | 操作记录 id，App 不用理会 |

`log` 的 `kind` 与 `status` 同值：`submitted`（text＝捐血者的话）、`processing`（text 空）、`more_time`（text＝原因，另有 dueAt）、`resolved`（text＝回复，另有 outcome）。

## 期限 `dueAt`

送出日之后第 3 个工作天的 23:59:59（马来西亚时间 UTC+8），星期六、日不算，公共假期不另外处理。例：星期一送出 → 星期四；星期五、六、日送出 → 星期三。规则只接受送出后 2 到 7 天之间的日期。

## 捐血者 App

- **送出**：`set` 只写 `recordId, userId, message, status:'submitted', submittedAt, dueAt, log:[一行]`，多写任何栏位都会被拒绝。`log[0].text` 必须等于 `message`。
- **解决后再回报**：`update` 写新的 `message, status:'submitted', submittedAt, dueAt`，`log` 加一行，并用 `FieldValue.delete()` 删掉 `delayReason, outcome, reply, resolvedAt`。未解决前不能再送。
- **读**：可以直接读／监听自己那笔，还没有回报时文件不存在，不会报错。查列表要带 `where('userId', '==', uid)`。
- **修改历史**：`donationRecords/{id}/history` 现在开放给记录本人读。栏位 `action`（created / edited / cancelled）、`by`（uid）、`at`、`reason`、`changes: {栏位: {from, to}}`。捐血者读不到管理员名字，「谁」请写「血库职员」。`changes.notes` 是内部备注，不要显示；只改了 notes 的那一笔整笔不显示（连原因也不要显示）。
- **通知**：类型 `donation_report`，`relatedId` = 记录 id，点了打开捐血记录详情。只有 `more_time` 和 `resolved` 会发（开始处理不发）。

## 管理员 App

- 只读。捐血记录详情有未解决的回报时，显示「捐血者回报问题」、内容、期限和状态，并写明「请在网页后台回复」。
- 登记的人（包括 Staff）看到后可以照常修改或取消记录；回复仍由网页的 Admin 发出。规则不准 Staff 改回报。

## 网页后台

- 回复、延期、转交都在网页做，每一步写操作记录（`report.*`）。
- 负责人：`assignedTo`，没有就用该活动／呼吁的负责人（`ownerId`，没有则 `createdBy`）。

## 上线顺序

先部署规则，两个 App 再发布。规则没部署前，App 送出会被拒绝，也读不到历史。
