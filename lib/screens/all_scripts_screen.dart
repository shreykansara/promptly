import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../providers/script_provider.dart';
import '../theme/app_theme.dart';
import '../widgets/script_actions.dart';
import '../widgets/script_card.dart';
import 'script_detail_screen.dart';

/// Full vertical list of all scripts with live title and body search.
class AllScriptsScreen extends ConsumerStatefulWidget {
  const AllScriptsScreen({super.key});

  @override
  ConsumerState<AllScriptsScreen> createState() => _AllScriptsScreenState();
}

class _AllScriptsScreenState extends ConsumerState<AllScriptsScreen> {
  final TextEditingController _searchController = TextEditingController();
  String _query = '';

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final scripts = ref.watch(scriptsProvider);
    final normalized = _query.trim().toLowerCase();
    final filtered = normalized.isEmpty
        ? scripts
        : scripts.where((script) {
            return script.displayTitle.toLowerCase().contains(normalized) ||
                script.body.toLowerCase().contains(normalized);
          }).toList();

    return Scaffold(
      appBar: AppBar(title: const Text('All scripts')),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 12),
            child: TextField(
              controller: _searchController,
              onChanged: (value) => setState(() => _query = value),
              style: const TextStyle(color: AppTheme.textPrimary),
              decoration: InputDecoration(
                hintText: 'Search scripts...',
                hintStyle: const TextStyle(color: AppTheme.textSecondary),
                prefixIcon: const Icon(
                  Icons.search_rounded,
                  color: AppTheme.textSecondary,
                ),
                suffixIcon: _query.isEmpty
                    ? null
                    : IconButton(
                        onPressed: () {
                          _searchController.clear();
                          setState(() => _query = '');
                        },
                        icon: const Icon(
                          Icons.close_rounded,
                          color: AppTheme.textSecondary,
                        ),
                      ),
                filled: true,
                fillColor: AppTheme.surfaceCard,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(16),
                  borderSide: BorderSide.none,
                ),
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 14,
                ),
              ),
            ),
          ),
          Expanded(
            child: filtered.isEmpty
                ? Center(
                    child: Text(
                      scripts.isEmpty
                          ? 'No scripts yet.'
                          : 'No scripts match "$_query".',
                      style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                            color: AppTheme.textSecondary,
                          ),
                    ),
                  )
                : ListView.separated(
                    padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
                    itemCount: filtered.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 12),
                    itemBuilder: (context, index) {
                      final script = filtered[index];
                      return ScriptCard(
                        script: script,
                        onTap: () {
                          Navigator.of(context).push(
                            MaterialPageRoute<void>(
                              builder: (_) =>
                                  ScriptDetailScreen(scriptId: script.id),
                            ),
                          );
                        },
                        onMenuSelected: (action) => handleScriptMenuAction(
                          context,
                          ref,
                          script,
                          action,
                        ),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }
}
