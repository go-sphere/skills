# Method Body Templates

Templates for the common method shapes. The interface assertion, file mapping, append-only rule, and
stub are in [service-completion.md](service-completion.md).

## Simple CRUD Template

Direct Ent call, no DAO layer (`<entity>` is the generated `ent/<entity>` subpackage, e.g. `xxx.FieldID` and `xxx.ByID`):
```go
// Create
func (s *Service) CreateXxx(ctx context.Context, req *v1.CreateXxxRequest) (*v1.CreateXxxResponse, error) {
    item, err := entbind.CreateXxx(s.db.Xxx.Create(), req.Xxx, entbind.IgnoreField(xxx.FieldID)).Save(ctx)
    if err != nil {
        return nil, err
    }
    return &v1.CreateXxxResponse{Xxx: s.render.Xxx(item)}, nil
}

// Get
func (s *Service) GetXxx(ctx context.Context, req *v1.GetXxxRequest) (*v1.GetXxxResponse, error) {
    item, err := s.db.Xxx.Get(ctx, req.Id)
    if err != nil {
        return nil, err
    }
    return &v1.GetXxxResponse{Xxx: s.render.Xxx(item)}, nil
}

// List (with pagination)
func (s *Service) ListXxx(ctx context.Context, req *v1.ListXxxRequest) (*v1.ListXxxResponse, error) {
    query := s.db.Xxx.Query()
    count, err := query.Clone().Count(ctx)
    if err != nil {
        return nil, err
    }
    totalPage, pageSize := conv.Page(count, int(req.PageSize))
    // Pages start at 0. Without this check a negative page becomes a negative SQL offset.
    if req.Page < 0 || req.Page >= int64(totalPage) {
        return &v1.ListXxxResponse{
            XxxList:   []*entpb.Xxx{},
            TotalSize: int64(count),
            TotalPage: int64(totalPage),
        }, nil
    }
    rows, err := query.Clone().Limit(pageSize).Order(xxx.ByID(sql.OrderDesc())).Offset(pageSize * int(req.Page)).All(ctx)
    if err != nil {
        return nil, err
    }
    return &v1.ListXxxResponse{
        XxxList: conv.Map(rows, s.render.Xxx),
        TotalSize: int64(count),
        TotalPage: int64(totalPage),
    }, nil
}

// Update
func (s *Service) UpdateXxx(ctx context.Context, req *v1.UpdateXxxRequest) (*v1.UpdateXxxResponse, error) {
    item, err := entbind.UpdateOneXxx(s.db.Xxx.UpdateOneID(req.Xxx.Id), req.Xxx).Save(ctx)
    if err != nil {
        return nil, err
    }
    return &v1.UpdateXxxResponse{Xxx: s.render.Xxx(item)}, nil
}

// Delete
func (s *Service) DeleteXxx(ctx context.Context, req *v1.DeleteXxxRequest) (*v1.DeleteXxxResponse, error) {
    if err := s.db.Xxx.DeleteOneID(req.Id).Exec(ctx); err != nil {
        return nil, err
    }
    return &v1.DeleteXxxResponse{}, nil
}
```

**When to use**: Method is `Create*`, `Get*`, `List*`, `Update*`, `Delete*` on single entity.

---

## Complex Logic → Usecase

For cross-entity transactions or complex flows:
```
internal/biz/<domain>/
```

```go
package service

type Usecase struct{}

func NewUsecase() *Usecase { return &Usecase{} }

func (u *Usecase) RunComplexFlow(ctx context.Context, userID int64) error {
    // TODO: implement
    return nil
}
```

Writes that must succeed together go in one `dao.WithTx` (Ent layouts):

```go
order, err := dao.WithTx(ctx, s.db.Client, func(ctx context.Context, client *ent.Client) (*ent.Order, error) {
    // use client here, never s.db: s.db is outside the transaction and can block on it
})
```

Keep file uploads, HTTP calls, and queue messages out of the callback. They hold the transaction open,
and a rollback does not undo them. Upload before it, and delete the file when it fails. Send messages
after it returns without an error.

Service uses usecase:
```go
func (s *Service) ComplexMethod(ctx context.Context, req *v1.ComplexRequest) (*v1.ComplexResponse, error) {
    if err := s.usecase.RunComplexFlow(ctx, req.UserId); err != nil {
        return nil, err
    }
    return &v1.ComplexResponse{}, nil
}
```

---

