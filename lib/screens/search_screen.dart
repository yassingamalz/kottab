import 'package:flutter/material.dart';
import 'package:kottab/config/app_colors.dart';
import 'package:kottab/config/lane_styles.dart';
import 'package:kottab/models/verse_set_model.dart';
import 'package:kottab/providers/app_store.dart';
import 'package:kottab/providers/search_provider.dart';
import 'package:kottab/screens/activity_detail_screen.dart';
import 'package:kottab/widgets/sessions/session_modal_launcher.dart';
import 'package:kottab/widgets/shared/forward_chevron.dart';
import 'package:provider/provider.dart';

/// Search over surahs, verse sets and the session log. Pops with the surah
/// id when a surah result is chosen (the caller opens it), opens the session
/// modal for a set result, and pushes the history for a session result.
class SearchScreen extends StatefulWidget {
  const SearchScreen({super.key});

  @override
  State<SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends State<SearchScreen> {
  late final TextEditingController _controller;
  final FocusNode _focus = FocusNode();

  @override
  void initState() {
    super.initState();
    final provider = context.read<SearchProvider>();
    _controller = TextEditingController(text: provider.currentQuery);
    WidgetsBinding.instance.addPostFrameCallback((_) => _focus.requestFocus());
  }

  @override
  void dispose() {
    _controller.dispose();
    _focus.dispose();
    super.dispose();
  }

  void _useHistory(String query) {
    _controller.text = query;
    _controller.selection = TextSelection.collapsed(offset: query.length);
    context.read<SearchProvider>().search(query);
  }

  Future<void> _open(SearchResult result) async {
    final provider = context.read<SearchProvider>();
    await provider.commitQuery(_controller.text);
    if (!mounted) return;
    switch (result.type) {
      case SearchResultType.surah:
        Navigator.of(context).pop<int>(result.surahId);
        break;
      case SearchResultType.verseSet:
        final id = VerseSet.makeId(result.surahId, result.startVerse!, result.endVerse!);
        final set = context.read<AppStore>().setById(id);
        await startSessionForSet(context, set);
        break;
      case SearchResultType.activity:
        Navigator.of(context).push(
          MaterialPageRoute(builder: (_) => const ActivityDetailScreen()),
        );
        break;
    }
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<SearchProvider>();
    final colors = context.kColors;
    final text = Theme.of(context).textTheme;
    final query = provider.currentQuery;

    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        appBar: AppBar(
          titleSpacing: 0,
          title: TextField(
            controller: _controller,
            focusNode: _focus,
            textInputAction: TextInputAction.search,
            onChanged: provider.search,
            onSubmitted: provider.commitQuery,
            decoration: InputDecoration(
              hintText: 'ابحث عن سورة أو آيات أو جلسة…',
              border: InputBorder.none,
              suffixIcon: query.isEmpty
                  ? null
                  : IconButton(
                      icon: const Icon(Icons.clear),
                      onPressed: () {
                        _controller.clear();
                        provider.clearSearch();
                      },
                    ),
            ),
          ),
        ),
        body: query.isEmpty
            ? _History(
                history: provider.searchHistory,
                onTap: _useHistory,
                onRemove: provider.removeFromHistory,
                onClear: provider.clearSearchHistory,
              )
            : provider.searchResults.isEmpty
                ? Center(
                    child: Text('لا توجد نتائج لـ "$query"',
                        style: text.bodyLarge?.copyWith(color: colors.textSecondary)),
                  )
                : ListView.separated(
                    padding: const EdgeInsets.all(16),
                    itemCount: provider.searchResults.length,
                    separatorBuilder: (_, __) => const SizedBox(height: 8),
                    itemBuilder: (context, i) => _ResultTile(
                      result: provider.searchResults[i],
                      onTap: () => _open(provider.searchResults[i]),
                    ),
                  ),
      ),
    );
  }
}

class _ResultTile extends StatelessWidget {
  final SearchResult result;
  final VoidCallback onTap;
  const _ResultTile({required this.result, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final colors = context.kColors;
    final text = Theme.of(context).textTheme;
    final IconData icon;
    final Color color;
    final String subtitle;
    switch (result.type) {
      case SearchResultType.surah:
        icon = Icons.menu_book;
        color = AppColors.primary;
        subtitle = 'سورة · اضغط لعرض المجموعات';
        break;
      case SearchResultType.verseSet:
        icon = Icons.bookmark;
        color = result.status == MemorizationStatus.memorized
            ? AppColors.primary
            : result.status == MemorizationStatus.inProgress
                ? AppColors.amber
                : colors.textTertiary;
        subtitle = 'مجموعة آيات · ${result.status?.label ?? ''} · اضغط لتسجيل جلسة';
        break;
      case SearchResultType.activity:
        icon = result.session!.type.icon;
        color = result.session!.type.color;
        subtitle = result.session!.notes.isEmpty ? 'جلسة مسجلة' : result.session!.notes;
        break;
    }
    return Material(
      color: colors.card,
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: colors.border),
          ),
          child: Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(color: colors.tint(color), shape: BoxShape.circle),
                child: Icon(icon, color: context.kColors.ink(color), size: 20),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(result.displayText,
                        style: text.titleSmall?.copyWith(fontWeight: FontWeight.w600),
                        overflow: TextOverflow.ellipsis),
                    Text(subtitle,
                        style: text.bodySmall?.copyWith(color: colors.textSecondary),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis),
                  ],
                ),
              ),
              const ForwardChevron(),
            ],
          ),
        ),
      ),
    );
  }
}

class _History extends StatelessWidget {
  final List<String> history;
  final ValueChanged<String> onTap;
  final ValueChanged<String> onRemove;
  final VoidCallback onClear;

  const _History({
    required this.history,
    required this.onTap,
    required this.onRemove,
    required this.onClear,
  });

  @override
  Widget build(BuildContext context) {
    final colors = context.kColors;
    final text = Theme.of(context).textTheme;
    if (history.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.search, size: 56, color: colors.textTertiary),
              const SizedBox(height: 12),
              Text('ابحث باسم السورة، أو رقمها، أو نطاق الآيات مثل "١-٧"',
                  textAlign: TextAlign.center,
                  style: text.bodyMedium?.copyWith(color: colors.textSecondary)),
            ],
          ),
        ),
      );
    }
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Row(
          children: [
            Expanded(child: Text('عمليات البحث الأخيرة', style: text.titleSmall)),
            TextButton(onPressed: onClear, child: const Text('مسح الكل')),
          ],
        ),
        for (final q in history)
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: Icon(Icons.history, color: colors.textTertiary),
            title: Text(q),
            trailing: IconButton(
              icon: const Icon(Icons.close, size: 18),
              onPressed: () => onRemove(q),
            ),
            onTap: () => onTap(q),
          ),
      ],
    );
  }
}
