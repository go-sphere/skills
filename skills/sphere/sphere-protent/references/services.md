# Services

The examples use a table `Order` in a package `dbpb`. The full versions are in
`examples/shop/internal/service` of the protent repository.

## Errors

| Test | Meaning | Answer to the client |
|------|---------|----------------------|
| `protent.IsNotFound(err)` | No row, or the added condition of an `UpdateOneID` did not hold | 404, or 409 for the condition |
| `protent.IsConstraintError(err)` | Unique index, foreign key, or check | 409 or 400, after deciding which one it can be |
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
| A notification that comes twice | A unique index on the ID of the sender. A `ConstraintError` is a repetition |
| A request that is sent twice | A table of keys with a string `id`. Insert the key first, in the same transaction |
| Several rows in one transaction | Change them sorted by ID, and add `protent.Retry(3)` |

On MySQL a transaction reads a snapshot. Do not read a row, wait for a lock, and then use what was
read: lock with an update or `ForUpdate()` first, then read.

## Transactions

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

## Lists

```go
size := int(req.PageSize)
if size <= 0 || size > 100 {
	size = 20
}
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

## Relations

```go
itemsOf, err := s.db.Order.LoadOrderItemByOrderId(ctx, orders, func(q *db.OrderItemQuery) {
	q.Order(orderitem.ById())
}) // map[int64][]*dbpb.OrderItem, by the ID of the order
if err != nil {
	return nil, err
}
userOf, err := s.db.Order.LoadUserId(ctx, orders...) // map[int64]*dbpb.User, by the ID of the user
```

- A missing row has no entry in the map. Test for it before reading a field.
- `Limit` inside of the function is an error, because it would count for all orders together.
- To filter by the other table without loading it, use `order.HasUserIdWith(user.…)`.

## Joins and Reports

Define a message without the table option for the row, and read into it:

```go
rows, err := protent.QueryAs[apiv1.DaySales](ctx, s.db, sql.Expr(`
	SELECT day, SUM(amount) AS amount FROM payments WHERE day >= ? GROUP BY day ORDER BY day`, from))
```

The names of the result columns are those of the proto fields. Hand-written SQL must work on every
database the project uses, so test it there. PostgreSQL has `$1` for `?`. If the project uses it next
to another database, pass `sql.ExprFunc(func(b *sql.Builder) { b.WriteString("… >= ").Arg(from) })`:
`Arg` writes the right one.

## Many Rows

- `CreateBulk` is one statement. Split it with `slices.Chunk`: SQLite takes 32766 arguments, MySQL and PostgreSQL 65535.
- `GetMany` and `Load…` split their keys on their own. `IdIn(ids...)` does not.
- Delete old rows a few hundred at a time. One large delete holds its locks until it ends.
