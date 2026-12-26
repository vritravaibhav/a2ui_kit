// A second root into a surface, for child references that a2ui_core leaves
// as ids (components/nested_children.dart). Everything but the root is the
// surface's own: its components, data, catalogs, actions and errors.

import 'package:a2ui_core/a2ui_core.dart';
import 'package:a2ui_flutter/a2ui_flutter.dart';
import 'package:json_schema_builder/json_schema_builder.dart';

/// The surface an app knows, for a [surface] that may be a [NestedSurface]:
/// what a record kept by surface is kept by.
SurfaceModel<ComponentApi> hostSurfaceOf(SurfaceModel<ComponentApi> surface) =>
    surface is NestedSurface ? surface.host : surface;

/// [host] with a root of its own, whose children a component's `props` name
/// by id: a [NodeResolver] over it mounts them.
///
/// It owns nothing that needs disposing. Calls to the agent's functions made
/// inside it are cached apart from the host's, so a call the host makes with
/// the same arguments is sent once for each.
class NestedSurface extends SurfaceModel<ComponentImplementation> {
  /// A second root into [host].
  NestedSurface(this.host)
    : super(
        host.id,
        defaultCatalog: host.defaultCatalog,
        availableCatalogs: host.availableCatalogs.values,
        theme: host.theme,
        sendDataModel: host.sendDataModel,
        protocolVersion: host.protocolVersion,
        rootId: _rootId,
        callAgentFunction: host.callAgentFunction,
        maxAgentCallCacheEntries: host.maxAgentCallCacheEntries,
      );

  /// The surface.
  final SurfaceModel<ComponentImplementation> host;

  /// No component of an agent has this id: it is no identifier.
  static const String _rootId = '#a2ui_kit/children';
  static const String _catalogId = 'a2ui_kit/children';

  final ComponentModel _root = ComponentModel(_rootId, 'Children', const {
    'children': <ChildNode>[],
  }, catalog: _catalogId);

  /// Gives the root [children], each an id and the data scope it reads.
  void setChildren(List<ChildNode> children) =>
      _root.properties = {'children': children};

  /// A list of ids, which the binder passes on as it is, and of which the
  /// resolver mounts a [ChildNode] in its own data scope.
  late final CatalogImplementation _catalog = CatalogImplementation(
    id: _catalogId,
    protocolVersion: host.defaultCatalog?.protocolVersion,
    components: [
      ComponentImplementation(
        name: 'Children',
        schema: Schema.fromMap(const {
          'type': 'object',
          'properties': {
            'children': {
              'type': 'array',
              'items': {r'$ref': r'common_types.json#/$defs/ComponentId'},
            },
          },
        }),
        builder: (context, node, props, buildChild) =>
            throw UnsupportedError('The children are built, not their list.'),
      ),
    ],
  );

  late final SurfaceComponentsModel _components = _NestedComponents(
    host.componentsModel,
    _root,
  );

  @override
  SurfaceComponentsModel get componentsModel => _components;

  @override
  DataModel get dataModel => host.dataModel;

  @override
  CatalogImplementation resolveCatalog(
    String? catalogId, {
    String subject = 'Item',
  }) => catalogId == _catalogId
      ? _catalog
      : host.resolveCatalog(catalogId, subject: subject);

  @override
  Future<void> dispatchAction(
    Map<String, dynamic> payload,
    String sourceComponentId, {
    Map<String, Object?>? metadata,
  }) => host.dispatchAction(payload, sourceComponentId, metadata: metadata);

  @override
  Future<void> dispatchError(A2uiRendererError error) =>
      host.dispatchError(error);

  @override
  Future<void> dispatchWarning(A2uiWarning warning) =>
      host.dispatchWarning(warning);

  @override
  EventSource<A2uiRendererAction> get onAction => host.onAction;

  @override
  EventSource<A2uiRendererError> get onError => host.onError;

  @override
  EventSource<A2uiWarning> get onWarning => host.onWarning;

  @override
  bool get isDisposed => host.isDisposed;

  @override
  Map<String, Object?>? get metadata => host.metadata;

  @override
  set metadata(Map<String, Object?>? next) => host.metadata = next;

  @override
  ReadonlySignal<Map<String, Object?>?> get metadataSignal =>
      host.metadataSignal;

  @override
  Map<String, Object?>? get extensions => host.extensions;

  @override
  EventSource<Map<String, Object?>?> get onMetadataChanged =>
      host.onMetadataChanged;

  @override
  void setExtension(String key, Object? value) => host.setExtension(key, value);

  @override
  void removeExtension(String key) => host.removeExtension(key);

  /// Does nothing: what it holds is the host's.
  @override
  void dispose() {}
}

/// The host's components, and the root above them.
class _NestedComponents extends SurfaceComponentsModel {
  _NestedComponents(this._host, this._root);

  final SurfaceComponentsModel _host;
  final ComponentModel _root;

  @override
  ComponentModel? get(String id) => id == _root.id ? _root : _host.get(id);

  @override
  bool has(String id) => id == _root.id || _host.has(id);

  @override
  EventSource<ComponentModel> get onCreated => _host.onCreated;

  @override
  EventSource<String> get onDeleted => _host.onDeleted;

  @override
  Iterable<ComponentModel> get all => _host.all;

  @override
  List<ComponentModel> getAll() => _host.getAll();

  @override
  int get size => _host.size;

  @override
  Iterable<MapEntry<String, ComponentModel>> get entries => _host.entries;

  @override
  Iterable<String> get keys => _host.keys;

  @override
  Iterable<ComponentModel> get values => _host.values;

  @override
  void addComponent(ComponentModel component) => _host.addComponent(component);

  @override
  void insertComponents(Iterable<(int, ComponentModel)> components) =>
      _host.insertComponents(components);

  @override
  void removeComponent(String id) => _host.removeComponent(id);

  /// Does nothing: the components are the host's.
  @override
  void dispose() {}
}

// PORT STATUS: confidence=high todos=0 upstream=none
