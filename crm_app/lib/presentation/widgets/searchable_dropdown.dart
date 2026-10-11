import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../../core/theme/design_tokens.dart';
import '../../../data/models/company_model.dart';
import 'ops/ops.dart';

/// Shared searchable dropdown — **single implementation for the whole app**.
/// All screens below import this file; behavior is identical everywhere:
///
/// - [task_detail_page] (company, assign to/by)
/// - [tasks_list_page] (assignee filter)
/// - [order_form_page], [sale_detail_page], [deals_page], [sales_funnel_tab], [renewal_form_page]
/// - [expense_form_page], [expenses_list_page]
/// - [contact_detail_page], [contacts_list_page]
///
/// Includes: separate search vs display controllers, keyboard-safe overlay,
/// compact empty state, safe teardown on navigate back.
///
/// - Loading state indicator
/// - Keyboard navigation support
/// - Highlighted matching text in results
/// - Improved empty state UI
/// - Optional leading widget support
/// - Debounced search
/// - With IME open: panel stays below the field; short suggestion list under search
class SearchableDropdown<T> extends StatefulWidget {
  final List<T> items;
  final T? value;
  final String hintText;
  final String labelText;
  final String Function(T) itemLabelBuilder;
  final void Function(T?)? onChanged;
  final String? Function(String?)? validator;
  final Color dropdownColor;
  final Color textColor;
  final Color hintColor;
  final bool required;
  final VoidCallback? onAddNew;
  final bool isLoading;
  final Widget? Function(T)? leadingBuilder;
  final Widget? Function(T, String)? highlightBuilder;

  /// Called after the search overlay is inserted (e.g. parent can [Scrollable.ensureVisible]).
  final VoidCallback? onMenuOpened;

  const SearchableDropdown({
    super.key,
    required this.items,
    this.value,
    required this.hintText,
    required this.labelText,
    required this.itemLabelBuilder,
    this.onChanged,
    this.validator,
    required this.dropdownColor,
    required this.textColor,
    required this.hintColor,
    this.required = false,
    this.onAddNew,
    this.isLoading = false,
    this.leadingBuilder,
    this.highlightBuilder,
    this.onMenuOpened,
  });

  @override
  State<SearchableDropdown<T>> createState() => _SearchableDropdownState<T>();
}

class _SearchableDropdownState<T> extends State<SearchableDropdown<T>>
    with WidgetsBindingObserver {
  final GlobalKey _anchorKey = GlobalKey();
  /// Closed field — selected label only (read-only).
  final TextEditingController _displayController = TextEditingController();
  final LayerLink _layerLink = LayerLink();
  final FocusNode _focusNode = FocusNode();
  String _savedDisplay = '';
  final ScrollController _scrollController = ScrollController();
  OverlayEntry? _overlayEntry;
  List<T> _filteredItems = [];
  bool _isOpen = false;
  int _highlightedIndex = -1;
  String _searchText = '';

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _filteredItems = widget.items;
    _syncDisplayFromValue();
    _focusNode.onKeyEvent = _onFieldKey;
  }

  void _syncDisplayFromValue() {
    if (widget.value == null) {
      _displayController.text = '';
      return;
    }
    final label = widget.itemLabelBuilder(widget.value as T);
    if (label.isNotEmpty) {
      _displayController.text = label;
    }
  }

  @override
  void didChangeMetrics() {
    // Keyboard dismiss on pop can rebuild overlay after this widget is inactive.
    if (!mounted || !_isOpen || _overlayEntry == null) return;
    _overlayEntry?.markNeedsBuild();
  }

  @override
  void deactivate() {
    _detachOverlay();
    super.deactivate();
  }

  @override
  void didUpdateWidget(SearchableDropdown<T> oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.value != oldWidget.value) {
      _syncDisplayFromValue();
    }
    if (widget.items != oldWidget.items) {
      if (!_isOpen) _syncDisplayFromValue();
      _filterItems(_isOpen ? _displayController.text : '');
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _detachOverlay();
    _displayController.removeListener(_onDisplaySearch);
    _displayController.dispose();
    _focusNode.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  void _onDisplaySearch() {
    if (!_isOpen) return;
    _filterItems(_displayController.text);
  }

  KeyEventResult _onFieldKey(FocusNode node, KeyEvent event) {
    if (!_isOpen) return KeyEventResult.ignored;
    if (event is! KeyDownEvent) return KeyEventResult.ignored;
    final key = event.logicalKey;
    final handled = key == LogicalKeyboardKey.arrowDown ||
        key == LogicalKeyboardKey.arrowUp ||
        key == LogicalKeyboardKey.enter ||
        key == LogicalKeyboardKey.escape;
    if (!handled) return KeyEventResult.ignored;
    _handleKeyEvent(event);
    return KeyEventResult.handled;
  }

  void _filterItems(String searchText) {
    if (!mounted) return;
    _searchText = searchText.toLowerCase();

    setState(() {
      _filteredItems = widget.items.where((item) {
        return widget
            .itemLabelBuilder(item)
            .toLowerCase()
            .contains(_searchText);
      }).toList();
      _highlightedIndex = _filteredItems.isNotEmpty ? 0 : -1;
    });
    if (_isOpen && mounted) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted || !_isOpen) return;
        _overlayEntry?.markNeedsBuild();
      });
    }
  }

  void _showOverlay() {
    if (!mounted || _isOpen) return;
    _savedDisplay = _displayController.text;
    _displayController.addListener(_onDisplaySearch);
    _displayController.clear();
    _filterItems('');
    setState(() => _isOpen = true);
    widget.onMenuOpened?.call();

    // Insert on the next frame so the opening tap does not hit the dismiss
    // barrier and immediately close the menu (common on Android).
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_isOpen || _overlayEntry != null) return;

      _overlayEntry = OverlayEntry(
        builder: (overlayContext) {
          // Anchor key — avoid [State.context] after route pop (inactive element).
          final anchorContext = _anchorKey.currentContext;
          if (anchorContext == null || !anchorContext.mounted) {
            WidgetsBinding.instance
                .addPostFrameCallback((_) => _detachOverlay());
            return const SizedBox.shrink();
          }
          final renderBox = anchorContext.findRenderObject() as RenderBox?;
          if (renderBox == null || !renderBox.hasSize) {
            return const SizedBox.shrink();
          }
          final size = renderBox.size;
          final media = MediaQuery.of(overlayContext);
          final viewInsetsBottom = media.viewInsets.bottom;
          // Visible viewport above system keyboard / IME.
          final safeHeight = media.size.height - viewInsetsBottom;
          final globalPosition = renderBox.localToGlobal(Offset.zero);

          final bottomSpace = safeHeight - globalPosition.dy - size.height;
          final topSpace = globalPosition.dy;
          final keyboardOpen = viewInsetsBottom > 0;

          // With the keyboard up, keep the panel below the field (above the IME).
          // Flipping above the field pushes the whole sheet too far up on long forms.
          final showAbove = !keyboardOpen &&
              bottomSpace < 140 &&
              topSpace > bottomSpace + 80;

          const searchAndChrome = 8.0;
          final addNewHeight = widget.onAddNew != null ? 52.0 : 0.0;
          final spaceForList = (showAbove ? topSpace : bottomSpace) -
              searchAndChrome -
              addNewHeight -
              12;
          // Shorter list when the keyboard is open — suggestions sit just under search.
          final listCap = keyboardOpen ? 140.0 : 200.0;
          final listMaxHeight = spaceForList.clamp(72.0, listCap);
          final panelCap = keyboardOpen ? 260.0 : 320.0;
          // Min height fits search row + compact empty state (avoids 31px overflow).
          final panelMin = keyboardOpen ? 140.0 : 160.0;
          final panelHeight = (searchAndChrome + listMaxHeight + addNewHeight)
              .clamp(panelMin, panelCap);

          final offsetY = showAbove
              ? -(panelHeight + size.height + 4)
              : size.height + 4;

          return Stack(
            children: [
              Positioned.fill(
                child: GestureDetector(
                  onTap: _removeOverlay,
                  behavior: HitTestBehavior.opaque,
                  child: Container(color: Colors.transparent),
                ),
              ),
              Positioned(
                width: size.width,
                child: CompositedTransformFollower(
                  link: _layerLink,
                  showWhenUnlinked: false,
                  offset: Offset(0, offsetY),
                  child: Material(
                    elevation: 8,
                    borderRadius: BorderRadius.circular(16),
                    color: widget.dropdownColor,
                    child: SizedBox(
                      height: panelHeight,
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(
                            color: widget.hintColor.withValues(alpha: 0.2),
                          ),
                        ),
                        child: Column(
                          children: [
                            Expanded(
                              child: _buildResultsList(maxHeight: listMaxHeight),
                            ),
                            if (widget.onAddNew != null) _buildAddNewOption(),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          );
        },
      );

      final overlay = Overlay.maybeOf(context);
      if (overlay == null) {
        _detachOverlay();
        if (mounted) setState(() {});
        return;
      }
      overlay.insert(_overlayEntry!);

      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted || !_isOpen) return;
        _focusNode.requestFocus();
        _overlayEntry?.markNeedsBuild();
      });
    });
  }

  /// Removes overlay without [setState] when the widget is tearing down.
  void _detachOverlay() {
    _displayController.removeListener(_onDisplaySearch);
    _focusNode.unfocus();
    if (_isOpen && _displayController.text != _savedDisplay) {
      _displayController.text = _savedDisplay;
    }
    _overlayEntry?.remove();
    _overlayEntry = null;
    _isOpen = false;
    _highlightedIndex = -1;
    _searchText = '';
  }

  void _handleKeyEvent(KeyEvent event) {
    if (event is! KeyDownEvent) return;

    if (event.logicalKey == LogicalKeyboardKey.arrowDown) {
      setState(() {
        if (_highlightedIndex < _filteredItems.length - 1) {
          _highlightedIndex++;
          _scrollToHighlighted();
        }
      });
    } else if (event.logicalKey == LogicalKeyboardKey.arrowUp) {
      setState(() {
        if (_highlightedIndex > 0) {
          _highlightedIndex--;
          _scrollToHighlighted();
        }
      });
    } else if (event.logicalKey == LogicalKeyboardKey.enter) {
      if (_highlightedIndex >= 0 && _highlightedIndex < _filteredItems.length) {
        _selectItem(_filteredItems[_highlightedIndex]);
      }
    } else if (event.logicalKey == LogicalKeyboardKey.escape) {
      _removeOverlay();
    }
  }

  void _scrollToHighlighted() {
    if (_highlightedIndex >= 0 && _scrollController.hasClients) {
      const itemHeight = 52.0;
      final targetOffset = _highlightedIndex * itemHeight;
      _scrollController.animateTo(
        targetOffset,
        duration: const Duration(milliseconds: 200),
        curve: Curves.easeInOut,
      );
    }
  }

  Widget _buildResultsList({double maxHeight = 160}) {
    if (_filteredItems.isEmpty) {
      return ConstrainedBox(
        constraints: BoxConstraints(maxHeight: maxHeight),
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(
                Icons.search_off,
                size: 22,
                color: widget.hintColor.withValues(alpha: 0.5),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      _searchText.isEmpty
                          ? 'No items available'
                          : 'No results for "$_searchText"',
                      style: TextStyle(
                        color: widget.hintColor,
                        fontSize: 13,
                        height: 1.25,
                      ),
                    ),
                    if (_searchText.isNotEmpty && widget.onAddNew != null)
                      Padding(
                        padding: const EdgeInsets.only(top: 4),
                        child: Text(
                          'Tap below to add new',
                          style: TextStyle(
                            color: widget.hintColor.withValues(alpha: 0.6),
                            fontSize: 11,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
      );
    }

    return Container(
      constraints: BoxConstraints(maxHeight: maxHeight),
      child: ListView.builder(
        controller: _scrollController,
        padding: EdgeInsets.zero,
        shrinkWrap: true,
        itemCount: _filteredItems.length,
        itemBuilder: (context, index) {
          final item = _filteredItems[index];
          final isSelected = widget.value != null && widget.value == item;
          final isHighlighted = index == _highlightedIndex;

          return _buildItem(item, isSelected, isHighlighted);
        },
      ),
    );
  }

  Widget _buildItem(T item, bool isSelected, bool isHighlighted) {
    final label = widget.itemLabelBuilder(item);

    return InkWell(
      onTap: () => _selectItem(item),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        decoration: BoxDecoration(
          color: isHighlighted
              ? widget.textColor.withValues(alpha: 0.1)
              : (isSelected ? widget.textColor.withValues(alpha: 0.08) : null),
          border: isHighlighted
              ? Border(left: BorderSide(color: widget.textColor, width: 3))
              : null,
        ),
        child: Row(
          children: [
            // Optional leading widget
            if (widget.leadingBuilder != null) ...[
              widget.leadingBuilder!(item) ?? const SizedBox.shrink(),
              const SizedBox(width: 12),
            ],
            Expanded(
              child: widget.highlightBuilder != null
                  ? (widget.highlightBuilder!(item, _searchText) ??
                        Text(
                          label,
                          style: TextStyle(
                            color: widget.textColor,
                            fontWeight: isSelected
                                ? FontWeight.bold
                                : FontWeight.normal,
                          ),
                        ))
                  : _buildHighlightedText(label),
            ),
            if (isSelected)
              Container(
                padding: const EdgeInsets.all(4),
                decoration: BoxDecoration(
                  color: widget.textColor,
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  Icons.check,
                  size: 14,
                  color: Theme.of(context).colorScheme.onPrimary,
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildHighlightedText(String text) {
    if (_searchText.isEmpty) {
      return Text(
        text,
        style: TextStyle(
          color: widget.textColor,
          fontWeight: FontWeight.normal,
        ),
      );
    }

    final lowerText = text.toLowerCase();
    final lowerSearch = _searchText.toLowerCase();
    final startIndex = lowerText.indexOf(lowerSearch);

    if (startIndex == -1) {
      return Text(
        text,
        style: TextStyle(
          color: widget.textColor,
          fontWeight: FontWeight.normal,
        ),
      );
    }

    final endIndex = startIndex + _searchText.length;

    return RichText(
      text: TextSpan(
        style: TextStyle(
          color: widget.textColor,
          fontWeight: FontWeight.normal,
        ),
        children: [
          TextSpan(text: text.substring(0, startIndex)),
          TextSpan(
            text: text.substring(startIndex, endIndex),
            style: TextStyle(
              color: widget.textColor,
              fontWeight: FontWeight.bold,
              backgroundColor: widget.textColor.withValues(alpha: 0.2),
            ),
          ),
          TextSpan(text: text.substring(endIndex)),
        ],
      ),
    );
  }

  Widget _buildAddNewOption() {
    return Column(
      children: [
        Divider(height: 1, color: widget.hintColor.withValues(alpha: 0.2)),
        InkWell(
          onTap: () {
            _removeOverlay();
            _displayController.clear();
            widget.onAddNew?.call();
          },
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(6),
                  decoration: BoxDecoration(
                    color: widget.textColor.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(AppRadius.md),
                  ),
                  child: Icon(
                    Icons.add_circle_outline,
                    size: 18,
                    color: widget.textColor,
                  ),
                ),
                const SizedBox(width: 12),
                Text(
                  'Add New Company',
                  style: TextStyle(
                    color: widget.textColor,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  void _selectItem(T item) {
    _savedDisplay = widget.itemLabelBuilder(item);
    widget.onChanged?.call(item);
    _removeOverlay();
  }

  void _removeOverlay() {
    _detachOverlay();
    if (mounted) {
      setState(() {});
    }
  }

  @override
  Widget build(BuildContext context) {
    return CompositedTransformTarget(
      key: _anchorKey,
      link: _layerLink,
      child: TextFormField(
          controller: _displayController,
          focusNode: _focusNode,
          readOnly: !_isOpen,
          showCursor: _isOpen,
          enableInteractiveSelection: _isOpen,
          style: TextStyle(color: widget.textColor),
          decoration: InputDecoration(
            labelText: widget.labelText,
            labelStyle: TextStyle(color: widget.hintColor),
            hintText: _isOpen && _savedDisplay.isNotEmpty
                ? _savedDisplay
                : widget.hintText,
            hintStyle: TextStyle(
              color: widget.hintColor.withValues(alpha: 0.6),
            ),
            prefixIcon: _isOpen
                ? Icon(Icons.search, color: widget.hintColor)
                : null,
            suffixIcon: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (widget.isLoading)
                  const Padding(
                    padding: EdgeInsets.only(right: 8),
                    child: SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    ),
                  ),
                if (_isOpen && _displayController.text.isNotEmpty)
                  IconButton(
                    icon: Icon(Icons.clear, color: widget.hintColor, size: 20),
                    onPressed: () {
                      _displayController.clear();
                      _filterItems('');
                      _focusNode.requestFocus();
                    },
                  )
                else if (!_isOpen &&
                    _displayController.text.isNotEmpty &&
                    !widget.required)
                  IconButton(
                    icon: Icon(Icons.clear, color: widget.hintColor, size: 20),
                    onPressed: () {
                      _savedDisplay = '';
                      _displayController.clear();
                      widget.onChanged?.call(null);
                    },
                  ),
                AnimatedRotation(
                  turns: _isOpen ? 0.5 : 0,
                  duration: const Duration(milliseconds: 200),
                  child: Icon(
                    Icons.keyboard_arrow_down,
                    color: widget.hintColor,
                  ),
                ),
              ],
            ),
            filled: true,
            fillColor: widget.dropdownColor,
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: BorderSide(
                color: widget.hintColor.withValues(alpha: 0.3),
              ),
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: BorderSide(
                color: widget.hintColor.withValues(alpha: 0.3),
              ),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: BorderSide(color: widget.textColor, width: 2),
            ),
            errorBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: BorderSide(color: Theme.of(context).colorScheme.error),
            ),
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 16,
              vertical: 16,
            ),
          ),
          validator: widget.validator,
          onTap: () {
            if (!_isOpen) _showOverlay();
          },
      ),
    );
  }
}

/// One search field and a list. Use this when a capsule already shows the value,
/// so opening the picker does not add a second field.
Future<void> showSearchPicker<T>({
  required BuildContext context,
  required String title,
  required List<T> items,
  required String Function(T item) itemLabel,
  T? selected,
  bool Function(T item)? isSelected,
  String searchHint = 'Search',
  String? addLabel,
  VoidCallback? onAdd,
  bool allowClear = false,
  required void Function(T? value) onSelected,
}) {
  final dark = Theme.of(context).brightness == Brightness.dark;
  return showBlurModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: dark ? const Color(0xFF22201C) : const Color(0xFFFFFBF5),
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
    ),
    builder: (ctx) {
      return _SearchPickerSheet<T>(
        title: title,
        items: items,
        itemLabel: itemLabel,
        selected: selected,
        isSelected: isSelected,
        searchHint: searchHint,
        addLabel: addLabel,
        onAdd: onAdd,
        allowClear: allowClear,
        onSelected: onSelected,
      );
    },
  );
}

class _SearchPickerSheet<T> extends StatefulWidget {
  const _SearchPickerSheet({
    required this.title,
    required this.items,
    required this.itemLabel,
    required this.selected,
    required this.isSelected,
    required this.searchHint,
    required this.addLabel,
    required this.onAdd,
    required this.allowClear,
    required this.onSelected,
  });

  final String title;
  final List<T> items;
  final String Function(T item) itemLabel;
  final T? selected;
  final bool Function(T item)? isSelected;
  final String searchHint;
  final String? addLabel;
  final VoidCallback? onAdd;
  final bool allowClear;
  final void Function(T? value) onSelected;

  @override
  State<_SearchPickerSheet<T>> createState() => _SearchPickerSheetState<T>();
}

class _SearchPickerSheetState<T> extends State<_SearchPickerSheet<T>> {
  final _search = TextEditingController();
  String _query = '';

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final ink = Theme.of(context).colorScheme.onSurface;
    final muted = Theme.of(context).colorScheme.onSurfaceVariant;
    final query = _query.trim().toLowerCase();
    final matches = widget.items.where((item) {
      if (query.isEmpty) return true;
      return widget.itemLabel(item).toLowerCase().contains(query);
    }).toList();
    final height = MediaQuery.sizeOf(context).height * 0.55;

    return Padding(
      padding: EdgeInsets.fromLTRB(
        16,
        12,
        16,
        MediaQuery.viewInsetsOf(context).bottom + 16,
      ),
      child: SizedBox(
        height: height,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              widget.title,
              style: TextStyle(
                color: ink,
                fontSize: 16,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _search,
              autofocus: true,
              onTapOutside: (_) =>
                  FocusManager.instance.primaryFocus?.unfocus(),
              scrollPadding: EdgeInsets.only(
                bottom: MediaQuery.viewInsetsOf(context).bottom + 180,
              ),
              style: TextStyle(color: ink, fontSize: 14),
              decoration: InputDecoration(
                isDense: true,
                hintText: widget.searchHint,
                prefixIcon: Icon(Icons.search, color: muted),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              onChanged: (value) => setState(() => _query = value),
            ),
            if (widget.allowClear && widget.selected != null)
              Align(
                alignment: Alignment.centerRight,
                child: TextButton(
                  onPressed: () {
                    Navigator.pop(context);
                    widget.onSelected(null);
                  },
                  child: const Text('Clear'),
                ),
              ),
            const SizedBox(height: 4),
            Expanded(
              child: matches.isEmpty
                  ? Center(
                      child: Text(
                        'No matches',
                        style: TextStyle(color: muted),
                      ),
                    )
                  : ListView.builder(
                      itemCount: matches.length,
                      itemBuilder: (context, index) {
                        final item = matches[index];
                        final chosen = widget.isSelected?.call(item) ??
                            item == widget.selected;
                        return ListTile(
                          dense: true,
                          contentPadding: EdgeInsets.zero,
                          title: Text(
                            widget.itemLabel(item),
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: ink,
                              fontWeight:
                                  chosen ? FontWeight.w600 : FontWeight.w500,
                            ),
                          ),
                          trailing: chosen
                              ? Icon(Icons.check_rounded, color: ink, size: 18)
                              : null,
                          onTap: () {
                            Navigator.pop(context);
                            widget.onSelected(item);
                          },
                        );
                      },
                    ),
            ),
            if (widget.onAdd != null)
              TextButton.icon(
                onPressed: () {
                  Navigator.pop(context);
                  widget.onAdd!();
                },
                icon: const Icon(Icons.add_rounded),
                label: Text(widget.addLabel ?? 'Add new'),
              ),
          ],
        ),
      ),
    );
  }
}

/// A specialized dropdown for Company selection - simplified design:
/// - Company name prominently
/// - Location/country as optional secondary info
/// - Clean and user-friendly display
class CompanyDropdown extends StatelessWidget {
  final List<Company> companies;
  final String? value;
  final String hintText;
  final String labelText;
  final void Function(String?)? onChanged;
  final String? Function(String?)? validator;
  final Color dropdownColor;
  final Color textColor;
  final Color hintColor;
  final bool required;
  final VoidCallback? onAddNew;
  final bool isLoading;

  const CompanyDropdown({
    super.key,
    required this.companies,
    this.value,
    required this.hintText,
    required this.labelText,
    this.onChanged,
    this.validator,
    required this.dropdownColor,
    required this.textColor,
    required this.hintColor,
    this.required = false,
    this.onAddNew,
    this.isLoading = false,
  });

  @override
  Widget build(BuildContext context) {
    return SearchableDropdown<Company>(
      items: companies,
      value: value != null
          ? companies.where((c) => c.id == value).firstOrNull
          : null,
      hintText: hintText,
      labelText: labelText,
      itemLabelBuilder: (company) {
        final loc = [
          if (company.location?.trim().isNotEmpty == true) company.location!.trim(),
          if (company.country?.trim().isNotEmpty == true) company.country!.trim(),
        ].join(', ');
        if (loc.isEmpty) return company.name;
        return '${company.name} · $loc';
      },
      onChanged: (company) => onChanged?.call(company?.id),
      validator: validator,
      dropdownColor: dropdownColor,
      textColor: textColor,
      hintColor: hintColor,
      required: required,
      onAddNew: onAddNew,
      isLoading: isLoading,
      leadingBuilder: (company) {
        return _CompanyAvatar(
          name: company.name,
          size: 36,
          backgroundColor: textColor.withValues(alpha: 0.1),
          textColor: textColor,
        );
      },
      highlightBuilder: (company, searchText) {
        return _CompanyListTile(
          company: company,
          searchText: searchText,
          textColor: textColor,
        );
      },
    );
  }
}

/// Simple avatar widget for company
class _CompanyAvatar extends StatelessWidget {
  final String name;
  final double size;
  final Color backgroundColor;
  final Color textColor;

  const _CompanyAvatar({
    required this.name,
    required this.size,
    required this.backgroundColor,
    required this.textColor,
  });

  @override
  Widget build(BuildContext context) {
    final initials = _getInitials(name);

    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: backgroundColor,
        borderRadius: BorderRadius.circular(size / 3),
      ),
      child: Center(
        child: Text(
          initials,
          style: TextStyle(
            color: textColor,
            fontWeight: FontWeight.bold,
            fontSize: size / 2.5,
          ),
        ),
      ),
    );
  }

  String _getInitials(String name) {
    final words = name.trim().split(' ');
    if (words.isEmpty) return '';
    if (words.length == 1) {
      return words[0].substring(0, words[0].length >= 2 ? 2 : 1).toUpperCase();
    }
    return '${words[0][0]}${words[1][0]}'.toUpperCase();
  }
}

/// Rich company list tile - simplified design showing only name + optional location
class _CompanyListTile extends StatelessWidget {
  final Company company;
  final String searchText;
  final Color textColor;

  const _CompanyListTile({
    required this.company,
    required this.searchText,
    required this.textColor,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        // Company name with highlighted search
        _buildHighlightedName(),
        // Show location as subtle secondary info (only if exists)
        if (company.location != null || company.country != null) ...[
          const SizedBox(height: 2),
          Text(
            _getLocationString(),
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 12,
              color: textColor.withValues(alpha: 0.5),
            ),
          ),
        ],
      ],
    );
  }

  Widget _buildHighlightedName() {
    if (searchText.isEmpty) {
      return Text(
        company.name,
        style: TextStyle(
          color: textColor,
          fontWeight: FontWeight.w600,
          fontSize: 14,
        ),
      );
    }

    final lowerName = company.name.toLowerCase();
    final lowerSearch = searchText.toLowerCase();
    final startIndex = lowerName.indexOf(lowerSearch);

    if (startIndex == -1) {
      return Text(
        company.name,
        style: TextStyle(
          color: textColor,
          fontWeight: FontWeight.w600,
          fontSize: 14,
        ),
      );
    }

    final endIndex = startIndex + searchText.length;

    return RichText(
      text: TextSpan(
        style: TextStyle(
          color: textColor,
          fontWeight: FontWeight.w600,
          fontSize: 14,
        ),
        children: [
          TextSpan(text: company.name.substring(0, startIndex)),
          TextSpan(
            text: company.name.substring(startIndex, endIndex),
            style: TextStyle(backgroundColor: textColor.withValues(alpha: 0.2)),
          ),
          TextSpan(text: company.name.substring(endIndex)),
        ],
      ),
    );
  }

  String _getLocationString() {
    if (company.location != null && company.country != null) {
      return '${company.location}, ${company.country}';
    }
    return company.location ?? company.country ?? '';
  }
}
