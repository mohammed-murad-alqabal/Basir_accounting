import 'package:basir_accounting_system/core/persistence/drift_inventory_shadow_read.dart';
import 'package:basir_accounting_system/core/persistence/drift_providers.dart';
import 'package:basir_accounting_system/core/persistence/drift_settings_shadow_read.dart';
import 'package:basir_accounting_system/features/inventory/domain/entities/inventory_item.dart';
import 'package:basir_accounting_system/features/inventory/domain/entities/stock_movement.dart';
import 'package:basir_accounting_system/features/inventory/domain/entities/warehouse.dart';
import 'package:basir_accounting_system/features/inventory/domain/repositories/inventory_repository.dart';
import 'package:basir_accounting_system/features/inventory/domain/repositories/stock_movement_repository.dart';
import 'package:basir_accounting_system/features/inventory/domain/repositories/warehouse_repository.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('inventory shadow-read defaults', () {
    test('all inventory slice flags are closed by default', () {
      final container = ProviderContainer();
      addTearDown(container.dispose);

      expect(container.read(driftWarehousesShadowReadEnabledProvider), isFalse);
      expect(
        container.read(driftInventoryItemsShadowReadEnabledProvider),
        isFalse,
      );
      expect(
        container.read(driftStockMovementsShadowReadEnabledProvider),
        isFalse,
      );
    });
  });

  group('DriftInventoryShadowReadComparator', () {
    test(
      'matches warehouse, item, and movement lists regardless of order',
      () async {
        final sink = InMemoryDriftShadowReadSink();
        final comparator = DriftInventoryShadowReadComparator(
          recorder: sink.record,
        );

        final warehouses = await comparator.compareWarehouses(
          operation: 'getAllWarehouses',
          sourceRead: () async => [_warehouse('w-2'), _warehouse('w-1')],
          candidateRead: () async => [_warehouse('w-1'), _warehouse('w-2')],
        );
        final items = await comparator.compareInventoryItems(
          operation: 'getAllItems',
          sourceRead: () async => [
            _inventoryItem(id: 'item-2'),
            _inventoryItem(),
          ],
          candidateRead: () async => [
            _inventoryItem(),
            _inventoryItem(id: 'item-2'),
          ],
        );
        final movements = await comparator.compareStockMovements(
          operation: 'getMovementsForItem',
          sourceRead: () async => [_movement(id: 'm-2'), _movement(id: 'm-1')],
          candidateRead: () async => [
            _movement(id: 'm-1'),
            _movement(id: 'm-2'),
          ],
        );

        expect(warehouses.outcome, DriftShadowReadOutcome.match);
        expect(items.outcome, DriftShadowReadOutcome.match);
        expect(movements.outcome, DriftShadowReadOutcome.match);
        expect(sink.events.map((event) => event.slice), [
          'warehouses',
          'inventory-items',
          'stock-movements',
        ]);
        expect(
          sink.events.map((event) => event.outcome),
          everyElement(DriftShadowReadOutcome.match),
        );
      },
    );

    test('records a mismatch without payload or user identity', () async {
      final events = <DriftShadowReadEvent>[];
      final comparator = DriftInventoryShadowReadComparator(
        recorder: (event) async => events.add(event),
        clock: () => DateTime.utc(2026, 8, 23, 12),
      );

      final result = await comparator.compareInventoryItems(
        operation: 'getAllItems',
        sourceRead: () async => [_inventoryItem(nameAr: 'المصدر')],
        candidateRead: () async => [_inventoryItem(nameAr: 'المرشح')],
      );

      expect(result.outcome, DriftShadowReadOutcome.mismatch);
      expect(events, hasLength(1));
      expect(events.single.slice, 'inventory-items');
      expect(events.single.operation, 'getAllItems');
      expect(events.single.recordedAt, DateTime.utc(2026, 8, 23, 12));
      expect(events.single.toString(), isNot(contains('المصدر')));
      expect(events.single.toString(), isNot(contains('user-1')));
    });

    test(
      'compares nullable entities and nullable item prices precisely',
      () async {
        final comparator = DriftInventoryShadowReadComparator(
          recorder: InMemoryDriftShadowReadSink().record,
        );

        final bothWarehousesMissing = await comparator.compareWarehouse(
          operation: 'getWarehouseById',
          sourceRead: () async => null,
          candidateRead: () async => null,
        );
        final oneWarehouseMissing = await comparator.compareWarehouse(
          operation: 'getWarehouseById',
          sourceRead: () async => null,
          candidateRead: () async => _warehouse('w-1'),
        );
        final bothItemsMissing = await comparator.compareInventoryItem(
          operation: 'getItemById',
          sourceRead: () async => null,
          candidateRead: () async => null,
        );
        final oneItemMissing = await comparator.compareInventoryItem(
          operation: 'getItemById',
          sourceRead: () async => _inventoryItem(),
          candidateRead: () async => null,
        );
        final pricesWithinEpsilon = await comparator.compareInventoryItem(
          operation: 'getItemBySku',
          sourceRead: () async =>
              _inventoryItem(id: 'priced', purchasePrice: 12),
          candidateRead: () async =>
              _inventoryItem(id: 'priced', purchasePrice: 12 + 1e-10),
        );
        final nullPriceDiffersFromZero = await comparator.compareInventoryItem(
          operation: 'getItemBySku',
          sourceRead: () async => _inventoryItem(id: 'nullable-price'),
          candidateRead: () async =>
              _inventoryItem(id: 'nullable-price', purchasePrice: 0),
        );

        expect(bothWarehousesMissing.outcome, DriftShadowReadOutcome.match);
        expect(oneWarehouseMissing.outcome, DriftShadowReadOutcome.mismatch);
        expect(bothItemsMissing.outcome, DriftShadowReadOutcome.match);
        expect(oneItemMissing.outcome, DriftShadowReadOutcome.mismatch);
        expect(pricesWithinEpsilon.outcome, DriftShadowReadOutcome.match);
        expect(
          nullPriceDiffersFromZero.outcome,
          DriftShadowReadOutcome.mismatch,
        );
      },
    );

    test('compares stock levels with a relative epsilon', () async {
      final comparator = DriftInventoryShadowReadComparator(
        recorder: InMemoryDriftShadowReadSink().record,
      );

      final insideEpsilon = await comparator.compareStockLevel(
        operation: 'getStockLevel',
        sourceRead: () async => 100,
        candidateRead: () async => 100 + 5e-8,
      );
      final outsideEpsilon = await comparator.compareStockLevel(
        operation: 'getStockLevel',
        sourceRead: () async => 100,
        candidateRead: () async => 100 + 1e-5,
      );

      expect(insideEpsilon.outcome, DriftShadowReadOutcome.match);
      expect(outsideEpsilon.outcome, DriftShadowReadOutcome.mismatch);
    });

    test(
      'records source and candidate errors without leaking exceptions',
      () async {
        final sink = InMemoryDriftShadowReadSink();
        final comparator = DriftInventoryShadowReadComparator(
          recorder: sink.record,
        );
        var candidateCalls = 0;

        final sourceError = await comparator.compareWarehouses(
          operation: 'sourceFailure',
          sourceRead: () async => throw StateError('private source detail'),
          candidateRead: () async {
            candidateCalls += 1;
            return <Warehouse>[];
          },
        );
        final candidateError = await comparator.compareInventoryItems(
          operation: 'candidateFailure',
          sourceRead: () async => <InventoryItem>[],
          candidateRead: () async =>
              throw StateError('private candidate detail'),
        );

        expect(sourceError.outcome, DriftShadowReadOutcome.sourceError);
        expect(candidateError.outcome, DriftShadowReadOutcome.candidateError);
        expect(candidateCalls, 0);
        expect(sink.events.map((event) => event.outcome), [
          DriftShadowReadOutcome.sourceError,
          DriftShadowReadOutcome.candidateError,
        ]);
        expect(
          sink.events.toString(),
          isNot(contains('private source detail')),
        );
        expect(
          sink.events.toString(),
          isNot(contains('private candidate detail')),
        );
      },
    );
  });

  group('ShadowReadWarehouseRepository', () {
    test('disabled mode returns source and never reads candidate', () async {
      final source = _FakeWarehouseRepository([_warehouse('source')]);
      final candidate = _FakeWarehouseRepository([_warehouse('candidate')]);
      final sink = InMemoryDriftShadowReadSink();
      final repository = ShadowReadWarehouseRepository(
        source: source,
        candidate: candidate,
        comparator: DriftInventoryShadowReadComparator(recorder: sink.record),
        enabled: false,
      );

      final result = await repository.getAllWarehouses();

      expect(result.single.nameAr, 'source');
      expect(candidate.readCalls, isEmpty);
      expect(sink.events, isEmpty);
    });

    test(
      'enabled mode shadows every read and sends every write to source',
      () async {
        final sourceWarehouse = _warehouse('source');
        final candidateWarehouse = _warehouse('candidate');
        final source = _FakeWarehouseRepository([
          sourceWarehouse,
        ], warehouseById: sourceWarehouse);
        final candidate = _FakeWarehouseRepository([
          candidateWarehouse,
        ], warehouseById: candidateWarehouse);
        final sink = InMemoryDriftShadowReadSink();
        final repository = ShadowReadWarehouseRepository(
          source: source,
          candidate: candidate,
          comparator: DriftInventoryShadowReadComparator(recorder: sink.record),
          enabled: true,
        );

        final allWarehouses = await repository.getAllWarehouses();
        final warehouse = await repository.getWarehouseById('warehouse-id');
        await repository.addWarehouse(_warehouse('added'));
        await repository.updateWarehouse(_warehouse('updated'));
        await repository.deleteWarehouse('deleted');

        expect(allWarehouses, same(source.values));
        expect(warehouse, same(source.warehouseById));
        expect(source.readCalls, {
          'getAllWarehouses': 1,
          'getWarehouseById': 1,
        });
        expect(candidate.readCalls, {
          'getAllWarehouses': 1,
          'getWarehouseById': 1,
        });
        expect(candidate.warehouseIds, ['warehouse-id']);
        expect(source.writeCount, 3);
        expect(candidate.writeCount, 0);
        expect(sink.events, hasLength(2));
        expect(
          sink.events.map((event) => event.outcome),
          everyElement(DriftShadowReadOutcome.mismatch),
        );
      },
    );
  });

  group('ShadowReadInventoryRepository', () {
    test(
      'enabled mode shadows every read and sends every write to source',
      () async {
        final sourceItem = _inventoryItem(id: 'source-item');
        final candidateItem = _inventoryItem(
          id: 'candidate-item',
          nameAr: 'candidate',
        );
        final source = _FakeInventoryRepository(
          items: [sourceItem],
          itemById: sourceItem,
          itemBySku: sourceItem,
        );
        final candidate = _FakeInventoryRepository(
          items: [candidateItem],
          itemById: candidateItem,
          itemBySku: candidateItem,
        );
        final sink = InMemoryDriftShadowReadSink();
        final repository = ShadowReadInventoryRepository(
          source: source,
          candidate: candidate,
          comparator: DriftInventoryShadowReadComparator(recorder: sink.record),
          enabled: true,
        );

        final allItems = await repository.getAllItems();
        final itemById = await repository.getItemById('lookup-id');
        final searchedItems = await repository.searchItems('needle');
        final itemBySku = await repository.getItemBySku('SKU-1');
        await repository.addItem(_inventoryItem(id: 'added'));
        await repository.updateItem(_inventoryItem(id: 'updated'));
        await repository.deleteItem('deleted');

        expect(allItems, same(source.items));
        expect(itemById, same(source.itemById));
        expect(searchedItems, same(source.items));
        expect(itemBySku, same(source.itemBySku));
        expect(source.readCalls, {
          'getAllItems': 1,
          'getItemById': 1,
          'searchItems': 1,
          'getItemBySku': 1,
        });
        expect(candidate.readCalls, source.readCalls);
        expect(candidate.itemIds, ['lookup-id']);
        expect(candidate.searchQueries, ['needle']);
        expect(candidate.skus, ['SKU-1']);
        expect(source.writeCount, 3);
        expect(candidate.writeCount, 0);
        expect(sink.events, hasLength(4));
        expect(
          sink.events.map((event) => event.outcome),
          everyElement(DriftShadowReadOutcome.mismatch),
        );
      },
    );
  });

  group('ShadowReadStockMovementRepository', () {
    test(
      'enabled mode shadows every read and sends every write to source',
      () async {
        final asOfDate = DateTime.utc(2026, 8, 23);
        final sourceMovements = [_movement(id: 'source-movement')];
        final candidateMovements = [
          _movement(id: 'candidate-movement', quantity: 99),
        ];
        final source = _FakeStockMovementRepository(
          movements: sourceMovements,
          stockLevel: 17.5,
        );
        final candidate = _FakeStockMovementRepository(
          movements: candidateMovements,
          stockLevel: 99,
        );
        final sink = InMemoryDriftShadowReadSink();
        final repository = ShadowReadStockMovementRepository(
          source: source,
          candidate: candidate,
          comparator: DriftInventoryShadowReadComparator(recorder: sink.record),
          enabled: true,
        );

        final byItem = await repository.getMovementsForItem(
          'item-1',
          warehouseId: 'warehouse-1',
          asOfDate: asOfDate,
        );
        final byReference = await repository.getMovementsByReference('ref-1');
        final stockLevel = await repository.getStockLevel(
          'item-2',
          warehouseId: 'warehouse-2',
          asOfDate: asOfDate,
        );
        await repository.addMovement(_movement(id: 'added'));
        await repository.addMovements([_movement(id: 'added-batch')]);

        expect(byItem, same(sourceMovements));
        expect(byReference, same(sourceMovements));
        expect(stockLevel, 17.5);
        expect(source.readCalls, {
          'getMovementsForItem': 1,
          'getMovementsByReference': 1,
          'getStockLevel': 1,
        });
        expect(candidate.readCalls, source.readCalls);
        expect(candidate.itemIds, ['item-1']);
        expect(candidate.warehouseIds, ['warehouse-1']);
        expect(candidate.asOfDates, [asOfDate]);
        expect(candidate.referenceIds, ['ref-1']);
        expect(candidate.stockLevelItemIds, ['item-2']);
        expect(candidate.stockLevelWarehouseIds, ['warehouse-2']);
        expect(candidate.stockLevelAsOfDates, [asOfDate]);
        expect(source.writeCount, 2);
        expect(candidate.writeCount, 0);
        expect(sink.events, hasLength(3));
        expect(
          sink.events.map((event) => event.outcome),
          everyElement(DriftShadowReadOutcome.mismatch),
        );
      },
    );
  });
}

Warehouse _warehouse(String name) => Warehouse(
  id: name,
  nameAr: name,
  nameEn: name,
  createdAt: DateTime.utc(2026, 8, 23),
  updatedAt: DateTime.utc(2026, 8, 23),
  userId: 'user-1',
);

InventoryItem _inventoryItem({
  String id = 'item-1',
  String nameAr = 'Item',
  double? purchasePrice,
}) => InventoryItem(
  id: id,
  nameAr: nameAr,
  nameEn: 'Item',
  createdAt: DateTime.utc(2026, 8, 23),
  updatedAt: DateTime.utc(2026, 8, 23),
  purchasePrice: purchasePrice,
  userId: 'user-1',
);

StockMovement _movement({required String id, double quantity = 1}) =>
    StockMovement(
      id: id,
      itemId: 'item-1',
      warehouseId: 'warehouse-1',
      type: StockMovementType.inbound,
      quantity: quantity,
      unitCost: 2,
      date: DateTime.utc(2026, 8, 23),
      createdAt: DateTime.utc(2026, 8, 23),
      userId: 'user-1',
    );

class _FakeWarehouseRepository implements WarehouseRepository {
  _FakeWarehouseRepository(this.values, {this.warehouseById});

  final List<Warehouse> values;
  final Warehouse? warehouseById;
  final Map<String, int> readCalls = {};
  final List<String> warehouseIds = [];
  int writeCount = 0;

  void _recordRead(String method) {
    readCalls[method] = (readCalls[method] ?? 0) + 1;
  }

  @override
  Future<List<Warehouse>> getAllWarehouses() async {
    _recordRead('getAllWarehouses');
    return values;
  }

  @override
  Future<Warehouse?> getWarehouseById(String id) async {
    _recordRead('getWarehouseById');
    warehouseIds.add(id);
    return warehouseById;
  }

  @override
  Future<void> addWarehouse(Warehouse warehouse) async {
    writeCount += 1;
  }

  @override
  Future<void> updateWarehouse(Warehouse warehouse) async {
    writeCount += 1;
  }

  @override
  Future<void> deleteWarehouse(String id) async {
    writeCount += 1;
  }
}

class _FakeInventoryRepository implements InventoryRepository {
  _FakeInventoryRepository({
    required this.items,
    this.itemById,
    this.itemBySku,
  });

  final List<InventoryItem> items;
  final InventoryItem? itemById;
  final InventoryItem? itemBySku;
  final Map<String, int> readCalls = {};
  final List<String> itemIds = [];
  final List<String> searchQueries = [];
  final List<String> skus = [];
  int writeCount = 0;

  void _recordRead(String method) {
    readCalls[method] = (readCalls[method] ?? 0) + 1;
  }

  @override
  Future<List<InventoryItem>> getAllItems() async {
    _recordRead('getAllItems');
    return items;
  }

  @override
  Future<InventoryItem?> getItemById(String id) async {
    _recordRead('getItemById');
    itemIds.add(id);
    return itemById;
  }

  @override
  Future<void> addItem(InventoryItem item) async {
    writeCount += 1;
  }

  @override
  Future<void> updateItem(InventoryItem item) async {
    writeCount += 1;
  }

  @override
  Future<void> deleteItem(String id) async {
    writeCount += 1;
  }

  @override
  Future<List<InventoryItem>> searchItems(String query) async {
    _recordRead('searchItems');
    searchQueries.add(query);
    return items;
  }

  @override
  Future<InventoryItem?> getItemBySku(String sku) async {
    _recordRead('getItemBySku');
    skus.add(sku);
    return itemBySku;
  }
}

class _FakeStockMovementRepository implements StockMovementRepository {
  _FakeStockMovementRepository({
    required this.movements,
    required this.stockLevel,
  });

  final List<StockMovement> movements;
  final double stockLevel;
  final Map<String, int> readCalls = {};
  final List<String> itemIds = [];
  final List<String?> warehouseIds = [];
  final List<DateTime?> asOfDates = [];
  final List<String> referenceIds = [];
  final List<String> stockLevelItemIds = [];
  final List<String?> stockLevelWarehouseIds = [];
  final List<DateTime?> stockLevelAsOfDates = [];
  int writeCount = 0;

  void _recordRead(String method) {
    readCalls[method] = (readCalls[method] ?? 0) + 1;
  }

  @override
  Future<List<StockMovement>> getMovementsForItem(
    String itemId, {
    String? warehouseId,
    DateTime? asOfDate,
  }) async {
    _recordRead('getMovementsForItem');
    itemIds.add(itemId);
    warehouseIds.add(warehouseId);
    asOfDates.add(asOfDate);
    return movements;
  }

  @override
  Future<List<StockMovement>> getMovementsByReference(
    String referenceId,
  ) async {
    _recordRead('getMovementsByReference');
    referenceIds.add(referenceId);
    return movements;
  }

  @override
  Future<void> addMovement(StockMovement movement) async {
    writeCount += 1;
  }

  @override
  Future<void> addMovements(List<StockMovement> movements) async {
    writeCount += 1;
  }

  @override
  Future<double> getStockLevel(
    String itemId, {
    String? warehouseId,
    DateTime? asOfDate,
  }) async {
    _recordRead('getStockLevel');
    stockLevelItemIds.add(itemId);
    stockLevelWarehouseIds.add(warehouseId);
    stockLevelAsOfDates.add(asOfDate);
    return stockLevel;
  }
}
