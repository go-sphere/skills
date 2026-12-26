# Tables

A top-level message with `option (sphere.protent.table)` is a table. Every field is a column.

```proto
syntax = "proto3";

package dbpb;

import "sphere/protent/protent.proto";

message Post {
  option (sphere.protent.table) = {
    indexes: [
      {fields: ["author_id", "created_at"], desc: ["created_at"]}
    ]
    checks: [{name: "score" expr: "score BETWEEN 0 AND 5"}]
  };

  int64 id = 1;
  int64 author_id = 2 [(sphere.protent.column) = {
    required: true
    references: "dbpb.Author"
    on_delete: ON_DELETE_CASCADE
  }];
  string slug = 3 [(sphere.protent.column) = {unique: true, required: true}];
  string body = 4 [(sphere.protent.column) = {text: true}];
  int32 score = 5;
  int64 created_at = 6 [(sphere.protent.column) = {auto_time: AUTO_TIME_CREATE}];
}
```

## Field Types

| Need | Write | Note |
|------|-------|------|
| Primary key | `int64 id = 1;` or `string id = 1;` | The field must be called `id`. The database makes an integer; a string comes from `default_func` or the caller |
| A value that can be absent | `optional` | Stored as NULL. Without it, an unset field is stored as zero |
| Money | `int64` in the smallest unit | Not `double` |
| A time | `int64` with `auto_time`, or `google.protobuf.Timestamp` | Follow the other tables. `auto_time` counts seconds unless `time_unit` says milliseconds |
| A status | An enum | Stored as its number; as a string when every value but zero has `(sphere.protent.enum_string)` |
| A short text | `string` | At most 255 characters. Set `size` for another limit |
| A long text | `string` with `text: true` | |
| A list, map, or structure read as a whole | `repeated`, `map`, or a message | Stored as JSON. Use a table instead when rows are searched, counted, or changed one by one |
| A field for a response only | `ignore: true` | Not a column. A `oneof` member needs it |

## Column Options

| Option | Choose it when |
|--------|----------------|
| `required` | Zero or empty is always a mistake. In an `optional` field only an unset value is rejected |
| `unique` | No two rows may share the value. NULLs do not collide, but empty strings do: make the field `optional` when it can be absent |
| `immutable` | The value is set at creation and never changes, such as an owner |
| `sensitive` | The value must not leave the service: hashes, tokens, keys |
| `default`, `default_func` | A new row needs a value the caller does not give. A function is registered as `func.<name>=import/path;Ident` in `buf.gen.yaml` |
| `auto_time` | Creation or update times |
| `update_func` | Every update writes a new value, such as a revision |
| `size`, `text`, `sql_type` | The default column type does not fit. `sql_type` is the last choice, with one entry for each dialect |
| `collation` | MySQL must ignore case in one column, such as `utf8mb4_general_ci` for an email. SQLite and PostgreSQL ignore the option, so also store the value in lower case |
| `references` | The column holds the key of another table. It generates `Has…With` and `Load…` |
| `on_delete` | The database must keep the relation true |

## Foreign Keys

1. Set `references` on every column that points to a table.
2. Add `on_delete` only when the answer to "what happens to this row when the other one is deleted" is settled.

| Answer | Value |
|--------|-------|
| It belongs to the other row and goes with it | `ON_DELETE_CASCADE` |
| The other row must not be deleted while this one exists | `ON_DELETE_RESTRICT` |
| It stays and points to nothing | `ON_DELETE_SET_NULL`, with an `optional` field |

3. Make the field `optional` or `required`. A plain field stores zero, which points to no row.
4. Make the column `unique` or the first one of an index.
5. Leave `on_delete` out for tables that are archived, moved, or written faster than a lock on the other row allows.

## Indexes

1. Write the query first. Put the columns compared with `=` first, then the one that sorts or has a range.
2. List a column in `desc` when the query sorts it the other way from the rest.
3. Make a rule of the data a unique index over its columns. A check in Go before the insert does not stop two requests.
4. Do not index a column that is already the first one of another index.

| Option | MySQL and MariaDB | PostgreSQL | SQLite |
|--------|-------------------|------------|--------|
| `desc` | yes | yes | yes |
| `prefix`, for `text` columns | yes | The index ends before the column. If it is the first one, a hash index on it alone, for `=` only | The index has the whole value |
| `where` | Every row is in the index, and a unique one is refused | yes | yes |

## Checks

`checks` holds SQL with the names of columns. Use one for a rule that must hold whatever the code
does, such as `stock >= 0`. A write that breaks it is a `ConstraintError`. It is not a replacement for
request validation, because its error does not say which field is wrong.

## Mistakes to Avoid

| Mistake | Result |
|---------|--------|
| `strategy: all` is missing in `buf.gen.yaml` | The client has the tables of one directory only |
| A field is renamed | A new empty column. Keep the old one with `name: "old_name"` |
| A boolean per state instead of one status | Rows with states that exclude each other |
| A soft delete without `optional` | Zero looks like a time. Use `optional int64 deleted_at` and `DeletedAtIsNil()` |
| A list of IDs in JSON | No index, no foreign key, no `Load…`. Use a table between |
