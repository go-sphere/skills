# Services

The examples use a table `Order` in a package `dbpb`. The full versions are in
`examples/shop/internal/service` of the protent repository.

## Errors

| Test | Meaning | Answer to the client |
|------|---------|----------------------|
| `protent.IsNotFound(err)` | No row, or the added condition of an `UpdateOneID` did not hold | 404, or 409 for the condition |
| `protent.IsUniqueError(err)` | Duplicate key on a unique index | 409 |
| `protent.IsForeignKeyError(err)` | Missing parent row or referenced row cannot be deleted | 409 or 400 |
| `protent.IsCheckError(err)` | Row failed a SQL `CHECK` constraint | 400 |
| `protent.IsConstraintError(err)` | Superset of unique, foreign key, check, and other DB constraints | 409 or 400 |
| `protent.IsValidationError(err)` | Invalid input or query option before a statement runs | 400 |
| Anything else | A failure of the database | Return it as it is |

Translate at the end of the method, not inside of the transaction function: `Retry` has to see the
original error.

## Update from a Request

```go
updated, err := s.db.Profile.UpdateOneID(userID).
	SetProfile(req.Profile, protent.Only(profile.FieldNickname, profile.FieldAvatar)).
	Save(ctx)
if err != nil {
	return nil, err
}
return profile.Redact(updated), nil
```

- An update writes zero fields too, except sensitive ones. `Only` says which fields the request may change.
- With a `FieldMask`, reject every path that is not in a fixed list, then pass the paths to `Only`.
- The ID comes from the login for a user's own data, never from the body.

## Changes That Can Overlap

| Case | Pattern |
|------|---------|
| A counter or stock | `Update().Where(sku.IdEQ(id), sku.StockGTE(n)).AddStock(-n).Save(ctx)`. Zero rows means there is not enough |
| A status that moves forward | `UpdateOneID(id).Where(order.StatusEQ(PENDING)).SetStatus(PAID)`. `IsNotFound` means that someone else moved it |
| An edit of what a person saw | A `version` column in `Where`, and `AddVersion(1)` |
| Create it or add to it | `Create()….OnConflictColumns(cartitem.FieldUserId, cartitem.FieldSkuId).AddQuantity(1).Exec(ctx)`. An upsert returns no row |
| A notification that comes twice | A unique index on the ID of the sender. `IsUniqueError` is a repetition |
| A request that is sent twice | A table of keys with a string `id`. Insert the key first, in the same transaction |
| Several rows in one transaction | Change them sorted by ID, and add `protent.Retry(3)` |

On MySQL a transaction reads a snapshot. Do not read a row, wait for a lock, and then use what was
read: lock with an update or `ForUpdate()` first, then read.

## Transactions and Observability

```go
placed, err := protent.InTx(ctx, s.db, func(ctx context.Context, tx *db.Client) (*dbpb.Order, error) {
	o, err := tx.Order.Create().SetOrder(order).Save(ctx)
	if err != nil {
		return nil, err
	}
	return o, tx.Event.Create().SetOrderId(o.Id).Exec(ctx)
}, protent.Retry(3))
```

- `Retry` runs the whole function again. Do not send a mail, call another service, or change a variable outside of it.
- For a message to another system, write a row in the same transaction and let a job deliver it.
- `tx.OnCommit(func() { … })` is for work that may be lost, such as clearing a cache.
- Keep calls to other services out of a transaction. SQLite has one writer, and others wait for it.
- On PostgreSQL any error ends the transaction, also a `ConstraintError` that the code handles. Return it and handle it outside, or use `OnConflictColumns(…).Ignore()`.
- Pass `tx` to helper functions. A second `WithTx` on it returns `protent.ErrTxStarted`.
- For read-only telemetry without external dependencies, wrap the driver with `protent.ObserveTx(drv, fn)` (reports `TxBegin`, `TxCommit`, `TxRollback` via `protent.TxEvent`) and read `protent.OpInfoFromContext(ctx)` (`Dialect`, `Table`, `Op`, `TxID`, `Attempt`). Neither alters execution or stores `Tx`/`Client` in `ctx`.

## Lists and JSON Queries

```go
orders, err := s.db.Order.Query().
	Where(order.UserIdEQ(userID)).
	Order(protent.Desc(order.FieldCreatedAt, order.FieldId)).
	Limit(size + 1).
	All(ctx)
```

- Sort by a unique column last, or rows repeat and go missing between pages.
- For a long list, start after the last row with `Or(CreatedAtLT(at), And(CreatedAtEQ(at), IdLT(id)))`. `Offset` reads all rows before the page.
- `Count` ignores `Limit` and `Offset`, so the same query gives the total.
- `protent.Asc` and `Desc` check a column name from a request. `sql.OrderByField` does not.
- For JSON columns (`repeated`, `map`, message), use `protent.JSON*` predicates instead of building `sqljson` paths from strings. Path segments (`string` keys, non-negative `int` array indexes) are bound as parameters across MySQL, MariaDB, PostgreSQL, and SQLite:
  - Presence and nulls: `JSONHasKey`, `JSONIsNull`, `JSONIsNotNull`
  - Comparisons: `JSONEQ`, `JSONNEQ`, `JSONGT`, `JSONGTE`, `JSONLT`, `JSONLTE`, `JSONIn`, `JSONNotIn`
  - Arrays and text: `JSONContains`, `JSONLenEQ`/`NEQ`/`GT`/`GTE`/`LT`/`LTE`, `JSONStringContains`/`HasPrefix`/`HasSuffix`
- `JSON*` handles `protojson` stringified `int64`/`uint64` and `enum_string` enums automatically. To match an `enum_string` enum inside a `protojson`-encoded `Message` column, wrap it with `protent.ProtoEnum(v)`.

## Relations

```go
itemsOf, err := s.db.Order.LoadOrderItemByOrderId(ctx, orders, func(q *db.OrderItemQuery) {
	q.Order(orderitem.ById())
}) // map[int64][]*dbpb.OrderItem, by the ID of the order
if err != nil {
	return nil, err
}
userOf, err := s.db.Order.LoadUserId(ctx, orders) // map[int64]*dbpb.User, by the ID of the user
```

- `GetMany(ctx, ids, opts...)`, `Load<Col>(ctx, ms, opts...)`, and `Load<Table>By<Col>(ctx, ms, opts...)` all take a slice plus optional query modifiers (`Select`, `Where`, `Order`).
- A missing row has no entry in the map. Test for it before reading a field.
- `Limit` or `Offset` inside `opts` is a `*ValidationError`, because it would cut off rows across keys.
- To filter by the other table without loading it, use `order.HasUserIdWith(user.…)`.

## Joins, Reports, and Streaming

Define a message without the table option for the row, and read into it:

```go
rows, err := protent.QueryAs[apiv1.DaySales](ctx, s.db, sql.Expr(`
	SELECT day, SUM(amount) AS amount FROM payments WHERE day >= ? GROUP BY day ORDER BY day`, from))
```

- `protent.QueryAs` / `protent.QueryAsSeq` take `sql.Querier`; `protent.RawAs` / `protent.RawAsSeq` take `(ctx, client, query, args...)`.
- On a table client, use `q.AllSeq(ctx)`, `c.Raw(ctx, q, args...)`, `c.RawSeq(ctx, q, args...)`, `c.RawQuery(ctx, querier)`, or `c.RawQuerySeq(ctx, querier)` (`Raw*` skips `ignore: true` and unknown columns).
- All `*Seq` methods return `iter.Seq2[T, error]` and close `rows` immediately if the caller breaks early.
- Column names match proto fields. PostgreSQL uses `$1` for `?`, so use `sql.ExprFunc(func(b *sql.Builder) { b.WriteString("… >= ").Arg(from) })` when supporting multiple dialects.

## Many Rows

- `CreateBulk` and `Upsert` auto-chunk within dialect parameter limits (running in a transaction when split), and accept `.BatchSize(n)` for an explicit cap.
- `GetMany` and `Load…` split their keys on their own. `IdIn(ids...)` does not.
- Use `Delete().Where(…).BatchSize(n)` to delete in primary-key chunks (releasing locks between batches outside a transaction), or `.Limit(n)` to cap deleted rows portably.
