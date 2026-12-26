// Child references inside a list of objects (`Tabs.tabs[].child`,
// `Accordion.items[].child`), mounted as CopilotKit's SurfaceView mounts
// them: after the list itself is resolved, so a list bound to data names
// children too (packages/react-core/src/v2/generative-ui/SurfaceView.tsx).
//
// a2ui_core mounts such a reference only in a list the schema gives no
// binding (generic_binder.dart, `hasPath`; node_resolver.dart,
// `NestedRef`): every prop of CopilotKit's catalog takes one, and the ids
// reach the component as text.

import 'dart:async';

import 'package:a2ui_core/a2ui_core.dart';
import 'package:a2ui_flutter/a2ui_flutter.dart';
import 'package:a2ui_kit/src/components/node_guard.dart';
import 'package:a2ui_kit/src/data/nested_surface.dart';
import 'package:a2ui_kit/src/foundation/node_watch.dart';
import 'package:a2ui_kit/src/ids/identifier.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';

/// The child node a reference in a component's resolved props names, or null
/// for no reference.
typedef NestedChildOf = KitNode? Function(Object? ref);

/// Mounts the children that [node]'s props name inside a list of objects,
/// and builds with them, again as one arrives or goes.
///
/// A child reads [node]'s data scope, its actions and errors are the
/// surface's, and a reference to [node] itself or to a component around it
/// is a cyclic one, reported once.
class NestedChildren extends StatefulWidget {
  /// Mounts the children [refs] name.
  const NestedChildren({
    required this.node,
    required this.refs,
    required this.builder,
    super.key,
  });

  /// The component.
  final KitNode node;

  /// What its resolved props hold in the places of a child: an id, or the
  /// node where a2ui_core mounted it.
  final Iterable<Object?> refs;

  /// Builds the component, given the node of each of [refs].
  final Widget Function(BuildContext context, NestedChildOf childOf) builder;

  @override
  State<NestedChildren> createState() => _NestedChildrenState();
}

class _NestedChildrenState extends State<NestedChildren> {
  NestedSurface? _surface;
  NodeResolver<ComponentImplementation>? _resolver;
  void Function()? _unsubscribe;

  /// The ids mounted, as the agent wrote them, each with the id of its
  /// component on the surface.
  Map<String, String> _ids = const {};
  final Map<String, _CyclicNode> _cyclic = {};
  bool _updating = false;

  void _attach() {
    final context = widget.node.context;
    if (context == null) return;
    final host = hostSurfaceOf(context.surface);
    if (host is! SurfaceModel<ComponentImplementation>) return;
    final surface = _surface = NestedSurface(host);
    _update();
    final resolver = _resolver = NodeResolver(surface);
    _unsubscribe = listenAfterFirst(
      resolver.rootNode.peek()!.props,
      (_) => _changed(),
    );
  }

  void _detach() {
    _unsubscribe?.call();
    _resolver?.dispose();
    _unsubscribe = null;
    _resolver = null;
    _surface = null;
    _ids = const {};
    _cyclic.clear();
  }

  /// Gives the surface the children of the props as they are now.
  void _update() {
    final surface = _surface;
    final context = widget.node.context;
    if (surface == null || context == null) return;
    final ids = <String, String>{};
    for (final ref in widget.refs) {
      if (ref is! String || ref.isEmpty || ids.containsKey(ref)) continue;
      // An `A2uiIdNormalizer` rewrites the ids of the components, but not
      // one in the data a bound list reads.
      final id =
          surface.host.componentsModel.has(ref) || isValidUax31Identifier(ref)
          ? ref
          : identifierFor(ref);
      if (_isAround(id)) {
        _cyclic[ref] ??= _reportCyclic(surface, id);
      } else {
        ids[ref] = id;
        _cyclic.remove(ref);
      }
    }
    if (mapEquals(ids, _ids)) return;
    _ids = ids;
    _updating = true;
    surface.setChildren([
      for (final id in ids.values.toSet())
        ChildNode(id, widget.node.dataPath, index: context.dataContext.index),
    ]);
    _updating = false;
  }

  /// Whether the component [id], in this data scope, is this one or one
  /// around it.
  bool _isAround(String id) {
    bool isIt(KitNode node) =>
        node.componentId == id && node.dataPath == widget.node.dataPath;
    if (isIt(widget.node)) return true;
    var found = false;
    context.visitAncestorElements((element) {
      final widget = element.widget;
      found = widget is NodeGuard && isIt(widget.node);
      return !found;
    });
    return found;
  }

  _CyclicNode _reportCyclic(NestedSurface surface, String id) {
    final dataPath = widget.node.dataPath;
    unawaited(
      surface.dispatchError(
        A2uiRendererError(
          code: 'CYCLIC_REFERENCE',
          surfaceId: surface.id,
          message:
              "Component '$id' at '$dataPath' is referenced by one "
              'of its own descendants; rendering a placeholder instead.',
        ),
      ),
    );
    return _CyclicNode(id, dataPath);
  }

  void _changed() {
    if (_updating || !mounted) return;
    final scheduler = SchedulerBinding.instance;
    if (scheduler.schedulerPhase == SchedulerPhase.persistentCallbacks) {
      scheduler.addPostFrameCallback((_) {
        if (mounted) setState(() {});
      });
    } else {
      setState(() {});
    }
  }

  @override
  void initState() {
    super.initState();
    _attach();
  }

  @override
  void didUpdateWidget(NestedChildren oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(widget.node, oldWidget.node)) {
      _detach();
      _attach();
    } else {
      _update();
    }
  }

  @override
  void dispose() {
    _detach();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final root = _resolver?.rootNode.peek();
    final nodes = {
      if (root != null)
        for (final node in ComponentProps(
          root.props.peek(),
        ).children('children'))
          node.componentId: node,
    };
    return widget.builder(
      context,
      (ref) => switch (ref) {
        final KitNode node => node,
        final String ref => _cyclic[ref] ?? nodes[_ids[ref]],
        _ => null,
      },
    );
  }
}

/// The stand-in for a cyclic reference, as a2ui_core makes one: its
/// container draws CopilotKit's fallback in its place.
class _CyclicNode implements KitNode {
  _CyclicNode(this.componentId, this.dataPath);

  @override
  final String componentId;

  @override
  final String dataPath;

  @override
  String get instanceId => componentId;

  @override
  String get type => placeholderType;

  @override
  ComponentImplementation? get impl => null;

  @override
  NodeState get state => NodeState.cyclic;

  @override
  ComponentContext? get context => null;

  @override
  final ReadonlySignal<NodeProps> props = signal(const {});

  @override
  final ReadonlySignal<Map<String, Object?>?> metadata = signal(null);

  @override
  final EventSource<void> onDestroyed = EventNotifier<void>();

  @override
  bool get disposed => false;

  @override
  bool get isPlaceholder => true;

  @override
  void addCleanup(void Function() cleanup) {}

  @override
  Map<String, Object?> toJson() => {
    'id': componentId,
    'type': type,
    'state': state.name,
  };
}

// PORT STATUS: confidence=high todos=0 upstream=packages/react-core/src/v2/generative-ui/SurfaceView.tsx
