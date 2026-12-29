/// Lightweight provider interface for [MdoraEditorController].
///
/// Decouples preview widgets from direct controller construction,
/// enabling the preview to be used with different controller sources.
library;

import '../editor/editor_controller.dart';

/// Provides access to a [MdoraEditorController].
///
/// This is a simple wrapper — widgets accept this instead of the
/// controller directly so the controller lifetime is managed by
/// the owning widget.
class MdoraEditorControllerProvider {
  final MdoraEditorController controller;

  const MdoraEditorControllerProvider(this.controller);
}
