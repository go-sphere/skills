# Ent Schema Examples

Code examples with entproto annotations. Use these patterns when implementing Ent schemas.

## Quick Reference

| Component | Required Pattern |
|-----------|------------------|
| Import | `entproto "github.com/go-sphere/entc-extensions/entproto/annotation"` |
| Schema | `entproto.Message()` in `Annotations()` |
| Primary Key | `field.Int64("id").Unique().Immutable().DefaultFunc(idgenerator.NextId).Annotations(entproto.Field(1))` |
| Regular Field | `entproto.Field(n)` with sequential numbers |
| Enum Field | `entproto.Field(n)` + `entproto.Enum(map[string]int32{...})` |
| Enum Values | With an Ent `Default`, that value is `0`; without one, start from `1` |
| Edge | `entproto.Skip()`, or `entproto.Field(n)` when the message must carry it |
| Struct or raw JSON | `entproto.Skip()` |

Schemas import the annotations from `entproto/annotation`. A project whose `go.mod` still requires
`github.com/go-sphere/entc-extensions/entproto` has a version before v0.1.0: keep the import that
its schemas use.

What the generated message and converters do with a field (`entc-extensions` v0.1.0 and later):

| Schema | Effect |
|--------|--------|
| `Sensitive()` | `entmap.ToProtoX` leaves the field empty. Put it on secrets, such as a password hash, and never on a field the API returns: it would be empty without an error |
| `Comment(...)` | Written to `entpb.proto` and from there to the generated Go code and swagger. Write it for API readers, with no internal notes |
| `field.UUID` | `string` in protobuf. `ToEntX` returns an error for an invalid value |

---

## Example 1: Order

```go
package schema

import (
    "time"

    "entgo.io/ent"
    "entgo.io/ent/schema"
    "entgo.io/ent/schema/field"
    "entgo.io/ent/schema/index"
    entproto "github.com/go-sphere/entc-extensions/entproto/annotation"
    "github.com/go-sphere/sphere/utils/idgenerator"
)

type Order struct{ ent.Schema }

func (Order) Annotations() []schema.Annotation {
    return []schema.Annotation{entproto.Message()}
}

func (Order) Fields() []ent.Field {
    return []ent.Field{
        field.Int64("id").
            Unique().
            Immutable().
            DefaultFunc(idgenerator.NextId).
            Annotations(entproto.Field(1)),
        field.Int64("user_id").
            Comment("Owner user ID").
            Annotations(entproto.Field(2)),
        field.String("order_no").
            NotEmpty().
            Unique().
            Annotations(entproto.Field(3)),
        field.Enum("status").
            Values("pending", "paid", "canceled", "done").
            Default("pending").
            Annotations(
                entproto.Field(4),
                entproto.Enum(map[string]int32{
                    "pending": 0, // the Ent default must be 0
                    "paid": 1,
                    "canceled": 2,
                    "done": 3,
                }),
            ),
        field.Int64("created_at").
            Immutable().
            DefaultFunc(func() int64 { return time.Now().Unix() }).
            Annotations(entproto.Field(5)),
        field.Int64("updated_at").
            DefaultFunc(func() int64 { return time.Now().Unix() }).
            UpdateDefault(func() int64 { return time.Now().Unix() }).
            Annotations(entproto.Field(6)),
    }
}

func (Order) Indexes() []ent.Index {
    return []ent.Index{
        index.Fields("user_id", "status", "created_at"),
        index.Fields("order_no").Unique(),
    }
}
```

---

## Example 2: Manual ID

Use manual IDs only when explicitly required by the approved design:

```go
field.String("id").
    Unique().
    Immutable().
    Annotations(entproto.Field(1)).
    Comment("External natural key")
```

---

## Enum Mapping Rule

Generation fails when the numbers do not follow the Ent `Default`.

Without a `Default`, start from `1`; `entproto` adds `<FIELD>_UNSPECIFIED = 0`:

```go
field.Enum("kind").
    Values("manual", "auto").
    Annotations(
        entproto.Field(7),
        entproto.Enum(map[string]int32{
            "manual": 1,
            "auto": 2,
        }),
    ),
```

With a `Default`, that value is `0`, as for `status` in Example 1. Adding or changing the default of
an existing enum field renumbers its values, which breaks proto compatibility: report it first.

---

JSON fields, extension entities, deprecated fields, and the custom-fields model have their own
examples in `ent-advanced-examples.md`.
