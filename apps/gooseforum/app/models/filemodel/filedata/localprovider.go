package filedata

import (
	"context"

	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/service/storageservice"
)

// localProvider stores file bytes in the PostgreSQL bytea column, which is the
// default behavior of the forum. It is registered as the local storage
// provider implementation so storageservice never needs to import this package.
type localProvider struct{}

func init() {
	// 注册本地 provider，使 storageservice.Current() 在默认（local）配置下可用。
	storageservice.RegisterLocalFactory(func() storageservice.Provider { return localProvider{} })
}
func (localProvider) Save(_ context.Context, name string, data []byte, contentType string) error {
	entity := GetByName(name)
	if entity.Id == 0 {
		// Row missing: create one (used by migration/import paths that write
		// through the provider abstraction while the active provider is local).
		entity = Entity{
			Name: name,
			Type: contentType,
			Data: data,
		}
		return builder().Create(&entity).Error
	}
	entity.Data = data
	entity.Type = contentType
	return builder().Where("id = ?", entity.Id).Updates(map[string]any{"content": data, "assert_type": contentType}).Error
}

func (localProvider) Get(_ context.Context, name string) ([]byte, string, error) {
	entity := GetByName(name)
	if entity.Id == 0 {
		return nil, "", storageservice.ErrNotFound
	}
	return entity.Data, entity.Type, nil
}

func (localProvider) GetRange(_ context.Context, name string, offset, length int64) ([]byte, string, error) {
	entity := GetByName(name)
	if entity.Id == 0 {
		return nil, "", storageservice.ErrNotFound
	}
	if offset >= int64(len(entity.Data)) {
		return []byte{}, entity.Type, nil
	}
	end := offset + length
	if end > int64(len(entity.Data)) {
		end = int64(len(entity.Data))
	}
	return entity.Data[offset:end], entity.Type, nil
}

func (localProvider) Delete(_ context.Context, name string) error {
	return DeleteByName(name)
}

func (localProvider) Exists(_ context.Context, name string) (bool, error) {
	entity := GetByName(name)
	return entity.Id != 0, nil
}
