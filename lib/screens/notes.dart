import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'planner.dart';
import 'test_page.dart';
import 'chatbot.dart';
import 'login_page.dart';
import '../theme/app_theme_controller.dart';
import '../theme/session_manager.dart';
import '../widgets/anxiety_button.dart';

class NotesPage extends StatefulWidget {
  const NotesPage({super.key});

  @override
  State<NotesPage> createState() => _NotesPageState();
}

class _NotesPageState extends State<NotesPage> {
  final TextEditingController _searchController = TextEditingController();
  List<_NoteItem> _notes = [];
  List<String> _customFolders = [];
  String _selectedFolder = '';
  String _searchQuery = '';
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    SessionManager.markActive();
    _initialize();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _initialize() async {
    await _loadFolders();
    await _loadNotes();
  }

  Future<String> _getCurrentUser() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString('current_user') ?? 'guest';
  }

  Future<void> _loadFolders() async {
    final prefs = await SharedPreferences.getInstance();
    final user = await _getCurrentUser();
    final raw = prefs.getString('note_folders_$user') ?? '[]';
    final decoded = List<String>.from(jsonDecode(raw));

    setState(() {
      _customFolders = decoded.where((f) => f.trim().isNotEmpty).toList();
    });
  }

  Future<void> _saveFolders() async {
    final prefs = await SharedPreferences.getInstance();
    final user = await _getCurrentUser();
    await prefs.setString('note_folders_$user', jsonEncode(_customFolders));
  }

  Future<void> _loadNotes() async {
    final prefs = await SharedPreferences.getInstance();
    final user = await _getCurrentUser();
    final raw = prefs.getString('notes_$user') ?? '[]';
    final decoded = List<Map<String, dynamic>>.from(jsonDecode(raw));
    final notes = decoded.map(_NoteItem.fromJson).toList()..sort(_sortNotes);

    final noteFolders = notes
        .map((n) => n.folder)
        .where((f) => f.trim().isNotEmpty)
        .toSet()
        .toList();

    for (final folder in noteFolders) {
      _includeFolder(folder);
    }
    await _saveFolders();

    setState(() {
      _notes = notes;
      _isLoading = false;
    });
  }

  Future<void> _saveNotes() async {
    final prefs = await SharedPreferences.getInstance();
    final user = await _getCurrentUser();
    final encoded = jsonEncode(_notes.map((e) => e.toJson()).toList());
    await prefs.setString('notes_$user', encoded);
  }

  void _includeFolder(String folder) {
    final normalized = folder.trim();
    if (normalized.isEmpty || _customFolders.contains(normalized)) return;
    _customFolders.add(normalized);
    _customFolders.sort();
  }

  void _upsertNote(_NoteItem note) {
    final index = _notes.indexWhere((n) => n.id == note.id);
    if (index >= 0) {
      _notes[index] = note;
    } else {
      _notes.add(note);
    }
    _includeFolder(note.folder);
    _notes.sort(_sortNotes);
  }

  int _sortNotes(_NoteItem a, _NoteItem b) {
    if (a.isPinned != b.isPinned) {
      return a.isPinned ? -1 : 1;
    }
    return b.updatedAt.compareTo(a.updatedAt);
  }

  List<String> get _allFolders {
    final set = {..._customFolders};
    for (final note in _notes) {
      if (note.folder.trim().isNotEmpty) {
        set.add(note.folder.trim());
      }
    }
    final list = set.toList()..sort();
    return list;
  }

  List<_NoteItem> get _filteredNotes {
    var list = _selectedFolder.isEmpty
        ? _notes
        : _notes.where((n) => n.folder == _selectedFolder).toList();

    final query = _searchQuery.trim().toLowerCase();
    if (query.isEmpty) return list;

    return list.where((note) {
      return note.title.toLowerCase().contains(query) ||
          note.content.toLowerCase().contains(query);
    }).toList();
  }

  Future<void> _openEditor({_NoteItem? note}) async {
    final defaultFolder = note?.folder ?? _selectedFolder;
    final result = await Navigator.push<_NoteItem>(
      context,
      MaterialPageRoute(
        builder: (_) => _NoteEditorPage(
          initial: note,
          defaultFolder: defaultFolder,
          folderOptions: _allFolders,
        ),
      ),
    );

    if (result == null) return;

    setState(() {
      _upsertNote(result);
    });

    await _saveFolders();
    await _saveNotes();
  }

  Future<void> _deleteNote(String id) async {
    setState(() {
      _notes.removeWhere((n) => n.id == id);
    });
    await _saveNotes();
  }

  Future<void> _togglePin(_NoteItem note) async {
    setState(() {
      final index = _notes.indexWhere((n) => n.id == note.id);
      if (index >= 0) {
        _notes[index] = note.copyWith(isPinned: !note.isPinned);
        _notes.sort(_sortNotes);
      }
    });
    await _saveNotes();
  }

  Future<void> _createFolder() async {
    final controller = TextEditingController();
    final created = await showDialog<String>(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: const Text('New Folder'),
          content: TextField(
            controller: controller,
            autofocus: true,
            decoration: const InputDecoration(hintText: 'Folder name'),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () {
                Navigator.pop(context, controller.text.trim());
              },
              child: const Text('Create'),
            ),
          ],
        );
      },
    );

    final folder = (created ?? '').trim();
    if (folder.isEmpty) return;

    setState(() {
      _includeFolder(folder);
      _selectedFolder = folder;
    });
    await _saveFolders();
  }

  Future<void> _moveNoteToFolder(_NoteItem note) async {
    final picked = await showModalBottomSheet<String>(
      context: context,
      builder: (context) {
        return SafeArea(
          child: ListView(
            shrinkWrap: true,
            children: [
              const ListTile(
                title: Text(
                  'Move Note To',
                  style: TextStyle(fontWeight: FontWeight.w700),
                ),
              ),
              ListTile(
                leading: const Icon(Icons.clear),
                title: const Text('No Folder'),
                trailing: note.folder.isEmpty ? const Icon(Icons.check) : null,
                onTap: () => Navigator.pop(context, ''),
              ),
              ..._allFolders.map(
                (folder) => ListTile(
                  leading: const Icon(Icons.folder_outlined),
                  title: Text(folder),
                  trailing: note.folder == folder ? const Icon(Icons.check) : null,
                  onTap: () => Navigator.pop(context, folder),
                ),
              ),
              ListTile(
                leading: const Icon(Icons.create_new_folder_outlined),
                title: const Text('New Folder'),
                onTap: () => Navigator.pop(context, '__new__'),
              ),
            ],
          ),
        );
      },
    );

    if (picked == null) return;

    String folder = picked;
    if (picked == '__new__') {
      await _createFolder();
      folder = _selectedFolder;
    }

    if (folder == note.folder) return;

    setState(() {
      final index = _notes.indexWhere((n) => n.id == note.id);
      if (index >= 0) {
        _upsertNote(
          note.copyWith(
            folder: folder,
            updatedAt: DateTime.now(),
          ),
        );
      }
    });

    await _saveFolders();
    await _saveNotes();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final scaffoldBg = isDark ? const Color(0xFF171717) : const Color(0xFFF2F2F7);
    final surface = isDark ? const Color(0xFF242424) : Colors.white;
    final borderColor = isDark ? const Color(0xFF3A3A3A) : const Color(0xFFE5E5EA);
    final primaryText = isDark ? Colors.white : const Color(0xFF171717);
    final secondaryText = isDark ? Colors.white70 : const Color(0xFF6A6A6A);

    final filtered = _filteredNotes;

    return Scaffold(
      backgroundColor: scaffoldBg,
      drawer: Drawer(
        child: ListView(
          padding: EdgeInsets.zero,
          children: [
            DrawerHeader(
              decoration: BoxDecoration(color: Theme.of(context).colorScheme.primary),
              child: Text(
                'Menu',
                style: TextStyle(
                  color: Theme.of(context).colorScheme.onPrimary,
                  fontSize: 24,
                ),
              ),
            ),
            ListTile(
              leading: const Icon(Icons.dashboard),
              title: const Text('Dashboard'),
              onTap: () => Navigator.popUntil(context, (r) => r.isFirst),
            ),
            ListTile(
              leading: const Icon(Icons.access_time),
              title: const Text('Planner'),
              onTap: () => Navigator.pushReplacement(
                context,
                MaterialPageRoute(builder: (_) => const PlannerPage()),
              ),
            ),
            ListTile(
              leading: const Icon(Icons.school),
              title: const Text('Test Generator'),
              onTap: () => Navigator.pushReplacement(
                context,
                MaterialPageRoute(builder: (_) => const TestPage()),
              ),
            ),
            ListTile(
              leading: const Icon(Icons.chat),
              title: const Text('Chatbot'),
              onTap: () => Navigator.pushReplacement(
                context,
                MaterialPageRoute(builder: (_) => const ChatbotPage()),
              ),
            ),
            const Divider(),
            ListTile(
              leading: const Icon(Icons.logout),
              title: const Text('Logout'),
              onTap: () async {
                await SessionManager.clearSession();
                if (context.mounted) {
                  Navigator.pushReplacement(
                    context,
                    MaterialPageRoute(builder: (_) => const LoginPage()),
                  );
                }
              },
            ),
          ],
        ),
      ),
      endDrawer: Drawer(
        child: ListView(
          padding: EdgeInsets.zero,
          children: [
            DrawerHeader(
              decoration: BoxDecoration(color: Theme.of(context).colorScheme.primary),
              child: Text(
                'Note Folders',
                style: TextStyle(
                  color: Theme.of(context).colorScheme.onPrimary,
                  fontSize: 24,
                ),
              ),
            ),
            ListTile(
              leading: const Icon(Icons.folder_open),
              title: const Text('All Notes'),
              selected: _selectedFolder.isEmpty,
              onTap: () {
                setState(() => _selectedFolder = '');
                Navigator.pop(context);
              },
            ),
            ..._allFolders.map(
              (folder) => ListTile(
                leading: const Icon(Icons.folder),
                title: Text(folder),
                selected: _selectedFolder == folder,
                onTap: () {
                  setState(() => _selectedFolder = folder);
                  Navigator.pop(context);
                },
              ),
            ),
            const Divider(),
            ListTile(
              leading: const Icon(Icons.add_circle),
              title: const Text('New Folder'),
              onTap: () async {
                Navigator.pop(context);
                await _createFolder();
              },
            ),
          ],
        ),
      ),
      appBar: AppBar(
        elevation: 0,
        backgroundColor: scaffoldBg,
        foregroundColor: primaryText,
        leading: Builder(
          builder: (context) {
            return IconButton(
              icon: const Icon(Icons.menu),
              onPressed: () => Scaffold.of(context).openDrawer(),
            );
          },
        ),
        title: Text(
          _selectedFolder.isEmpty ? 'All Notes' : _selectedFolder,
          style: TextStyle(fontWeight: FontWeight.w700, color: primaryText),
        ),
        actions: [
          Builder(
            builder: (context) {
              return IconButton(
                icon: const Icon(Icons.folder_open_outlined),
                tooltip: 'Note Folders',
                onPressed: () => Scaffold.of(context).openEndDrawer(),
              );
            },
          ),
        ],
      ),
      floatingActionButtonLocation: FloatingActionButtonLocation.endFloat,
      floatingActionButton: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          const AnxietyButton(),
          const SizedBox(height: 10),
          FloatingActionButton(
            backgroundColor: theme.colorScheme.primary,
            foregroundColor: theme.colorScheme.onPrimary,
            onPressed: () => _openEditor(),
            child: const Icon(Icons.edit_note_rounded),
          ),
        ],
      ),
      body: SafeArea(
        child: _isLoading
            ? const Center(child: CircularProgressIndicator())
            : Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 980),
                  child: Column(
                    children: [
                      Padding(
                        padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
                        child: TextField(
                          controller: _searchController,
                          onChanged: (value) {
                            setState(() => _searchQuery = value);
                          },
                          decoration: InputDecoration(
                            hintText: 'Search',
                            prefixIcon: const Icon(Icons.search),
                            filled: true,
                            fillColor: surface,
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(12),
                              borderSide: BorderSide.none,
                            ),
                          ),
                        ),
                      ),
                      Padding(
                        padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
                        child: Row(
                          children: [
                            Text(
                              '${filtered.length} Notes',
                              style: TextStyle(
                                color: secondaryText,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ),
                      ),
                      Expanded(
                        child: filtered.isEmpty
                            ? const _EmptyNotesState()
                            : ListView.builder(
                                padding: const EdgeInsets.fromLTRB(12, 0, 12, 20),
                                itemCount: filtered.length,
                                itemBuilder: (context, index) {
                                  final note = filtered[index];
                                  return _NoteCard(
                                    note: note,
                                    isDark: isDark,
                                    borderColor: borderColor,
                                    onTap: () => _openEditor(note: note),
                                    onTogglePin: () => _togglePin(note),
                                    onDelete: () => _deleteNote(note.id),
                                    onMoveToFolder: () => _moveNoteToFolder(note),
                                  );
                                },
                              ),
                      ),
                    ],
                  ),
                ),
              ),
      ),
    );
  }
}

class _FoldersDrawer extends StatelessWidget {
  const _FoldersDrawer({
    required this.selectedFolder,
    required this.folders,
    required this.onSelectAll,
    required this.onSelectFolder,
    required this.onCreateFolder,
  });

  final String selectedFolder;
  final List<String> folders;
  final VoidCallback onSelectAll;
  final ValueChanged<String> onSelectFolder;
  final VoidCallback onCreateFolder;

  @override
  Widget build(BuildContext context) {
    return Drawer(
      child: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Padding(
              padding: EdgeInsets.fromLTRB(16, 12, 16, 8),
              child: Text(
                'Folders',
                style: TextStyle(fontSize: 24, fontWeight: FontWeight.w700),
              ),
            ),
            ListTile(
              leading: const Icon(Icons.notes_outlined),
              title: const Text('All Notes'),
              selected: selectedFolder.isEmpty,
              onTap: onSelectAll,
            ),
            Expanded(
              child: ListView.builder(
                itemCount: folders.length,
                itemBuilder: (context, index) {
                  final folder = folders[index];
                  return ListTile(
                    leading: const Icon(Icons.folder_outlined),
                    title: Text(folder),
                    selected: selectedFolder == folder,
                    onTap: () => onSelectFolder(folder),
                  );
                },
              ),
            ),
            const Divider(height: 1),
            ListTile(
              leading: const Icon(Icons.create_new_folder_outlined),
              title: const Text('New Folder'),
              onTap: onCreateFolder,
            ),
          ],
        ),
      ),
    );
  }
}

class _NoteCard extends StatelessWidget {
  const _NoteCard({
    required this.note,
    required this.isDark,
    required this.borderColor,
    required this.onTap,
    required this.onTogglePin,
    required this.onDelete,
    required this.onMoveToFolder,
  });

  final _NoteItem note;
  final bool isDark;
  final Color borderColor;
  final VoidCallback onTap;
  final VoidCallback onTogglePin;
  final VoidCallback onDelete;
  final VoidCallback onMoveToFolder;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(14),
      child: Container(
        margin: const EdgeInsets.only(bottom: 10),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: isDark ? const Color(0xFF242424) : Colors.white,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: borderColor),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    note.title.isEmpty ? 'Untitled Note' : note.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.w700,
                      color: isDark ? Colors.white : const Color(0xFF171717),
                    ),
                  ),
                ),
                PopupMenuButton<String>(
                  onSelected: (value) {
                    if (value == 'pin') onTogglePin();
                    if (value == 'move') onMoveToFolder();
                    if (value == 'delete') onDelete();
                  },
                  itemBuilder: (_) => [
                    PopupMenuItem(
                      value: 'pin',
                      child: Text(note.isPinned ? 'Unpin' : 'Pin'),
                    ),
                    const PopupMenuItem(
                      value: 'move',
                      child: Text('Move to Folder'),
                    ),
                    const PopupMenuItem(
                      value: 'delete',
                      child: Text('Delete'),
                    ),
                  ],
                ),
              ],
            ),
            const SizedBox(height: 2),
            Text(
              _dateLabel(note.updatedAt),
              style: TextStyle(
                fontSize: 12,
                color: isDark ? Colors.white60 : const Color(0xFF8A8A8A),
                fontWeight: FontWeight.w600,
              ),
            ),
            if (note.folder.isNotEmpty) ...[
              const SizedBox(height: 6),
              Row(
                children: [
                  Icon(Icons.folder_outlined, size: 14, color: isDark ? Colors.white60 : const Color(0xFF7A7A7A)),
                  const SizedBox(width: 4),
                  Text(
                    note.folder,
                    style: TextStyle(
                      fontSize: 12,
                      color: isDark ? Colors.white70 : const Color(0xFF6A6A6A),
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ],
            const SizedBox(height: 8),
            Text(
              note.content.trim().isEmpty ? 'No additional text' : note.content,
              maxLines: 3,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                height: 1.35,
                color: isDark ? Colors.white : const Color(0xFF2A2A2A),
              ),
            ),
          ],
        ),
      ),
    );
  }

  static String _dateLabel(DateTime dt) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final day = DateTime(dt.year, dt.month, dt.day);
    final diff = today.difference(day).inDays;
    final hour12 = dt.hour == 0
        ? 12
        : dt.hour > 12
            ? dt.hour - 12
            : dt.hour;
    final minute = dt.minute.toString().padLeft(2, '0');
    final suffix = dt.hour >= 12 ? 'PM' : 'AM';

    if (diff == 0) return 'Today, $hour12:$minute $suffix';
    if (diff == 1) return 'Yesterday';
    return '${dt.month}/${dt.day}/${dt.year}';
  }
}

class _NoteEditorPage extends StatefulWidget {
  const _NoteEditorPage({
    this.initial,
    this.defaultFolder = '',
    this.folderOptions = const [],
  });

  final _NoteItem? initial;
  final String defaultFolder;
  final List<String> folderOptions;

  @override
  State<_NoteEditorPage> createState() => _NoteEditorPageState();
}

class _NoteEditorPageState extends State<_NoteEditorPage> {
  late final TextEditingController _titleController;
  late final TextEditingController _contentController;
  late String _selectedFolder;

  @override
  void initState() {
    super.initState();
    _titleController = TextEditingController(text: widget.initial?.title ?? '');
    _contentController = TextEditingController(
      text: widget.initial?.content ?? '',
    );
    _selectedFolder = widget.initial?.folder ?? widget.defaultFolder;
  }

  @override
  void dispose() {
    _titleController.dispose();
    _contentController.dispose();
    super.dispose();
  }

  void _saveAndExit() {
    final title = _titleController.text.trim();
    final content = _contentController.text.trim();

    if (title.isEmpty && content.isEmpty) {
      Navigator.pop(context);
      return;
    }

    final now = DateTime.now();
    final base = widget.initial ??
        _NoteItem(
          id: now.microsecondsSinceEpoch.toString(),
          title: '',
          content: '',
          updatedAt: now,
          isPinned: false,
          folder: '',
        );

    Navigator.pop(
      context,
      base.copyWith(
        title: title,
        content: content,
        updatedAt: now,
        folder: _selectedFolder.trim(),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final primaryText = isDark ? Colors.white : const Color(0xFF1E1E1E);

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, result) {
        if (!didPop) {
          _saveAndExit();
        }
      },
      child: Scaffold(
        backgroundColor: isDark ? const Color(0xFF171717) : Colors.white,
        appBar: AppBar(
          backgroundColor: isDark ? const Color(0xFF171717) : Colors.white,
          foregroundColor: primaryText,
          elevation: 0,
          leading: IconButton(
            onPressed: _saveAndExit,
            icon: const Icon(Icons.arrow_back),
          ),
          actions: [
            PopupMenuButton<String>(
              onSelected: (value) {
                setState(() {
                  _selectedFolder = value;
                });
              },
              itemBuilder: (_) => [
                const PopupMenuItem<String>(
                  value: '',
                  child: Text('No Folder'),
                ),
                ...widget.folderOptions.map(
                  (folder) => PopupMenuItem<String>(
                    value: folder,
                    child: Text(folder),
                  ),
                ),
              ],
              icon: const Icon(Icons.folder_outlined),
            ),
            TextButton.icon(
              onPressed: _saveAndExit,
              icon: const Icon(Icons.save_alt),
              label: const Text(
                'Save',
                style: TextStyle(fontWeight: FontWeight.w700),
              ),
            ),
          ],
        ),
        body: SafeArea(
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: TextField(
                  controller: _titleController,
                  style: TextStyle(
                    fontSize: 30,
                    fontWeight: FontWeight.w700,
                    color: primaryText,
                  ),
                  decoration: InputDecoration(
                    hintText: 'Title',
                    hintStyle: TextStyle(color: isDark ? Colors.white54 : Colors.black45),
                    border: InputBorder.none,
                  ),
                ),
              ),
              const Divider(height: 1),
              if (_selectedFolder.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
                  child: Row(
                    children: [
                      Icon(
                        Icons.folder_outlined,
                        size: 16,
                        color: isDark ? Colors.white60 : const Color(0xFF7A7A7A),
                      ),
                      const SizedBox(width: 6),
                      Text(
                        _selectedFolder,
                        style: TextStyle(
                          color: isDark ? Colors.white70 : const Color(0xFF666666),
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: TextField(
                    controller: _contentController,
                    expands: true,
                    minLines: null,
                    maxLines: null,
                    textAlignVertical: TextAlignVertical.top,
                    style: TextStyle(
                      fontSize: 18,
                      height: 1.4,
                      color: primaryText,
                    ),
                    decoration: InputDecoration(
                      hintText: 'Start typing...',
                      hintStyle: TextStyle(color: isDark ? Colors.white54 : Colors.black45),
                      border: InputBorder.none,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _EmptyNotesState extends StatelessWidget {
  const _EmptyNotesState();

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: const [
            Icon(Icons.sticky_note_2_outlined, size: 56, color: Color(0xFF9A9A9A)),
            SizedBox(height: 12),
            Text(
              'No Notes Yet',
              style: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.w700,
                color: Color(0xFF2A2A2A),
              ),
            ),
            SizedBox(height: 8),
            Text(
              'Tap the yellow note button to create your first note.',
              textAlign: TextAlign.center,
              style: TextStyle(color: Color(0xFF6A6A6A)),
            ),
          ],
        ),
      ),
    );
  }
}

class _NoteItem {
  const _NoteItem({
    required this.id,
    required this.title,
    required this.content,
    required this.updatedAt,
    required this.isPinned,
    this.folder = '',
  });

  final String id;
  final String title;
  final String content;
  final DateTime updatedAt;
  final bool isPinned;
  final String folder;

  _NoteItem copyWith({
    String? id,
    String? title,
    String? content,
    DateTime? updatedAt,
    bool? isPinned,
    String? folder,
  }) {
    return _NoteItem(
      id: id ?? this.id,
      title: title ?? this.title,
      content: content ?? this.content,
      updatedAt: updatedAt ?? this.updatedAt,
      isPinned: isPinned ?? this.isPinned,
      folder: folder ?? this.folder,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'title': title,
      'content': content,
      'updatedAt': updatedAt.toIso8601String(),
      'isPinned': isPinned,
      'folder': folder,
    };
  }

  static _NoteItem fromJson(Map<String, dynamic> json) {
    final rawContent = (json['content'] ?? '').toString();
    final isChecklist = json['isChecklist'] == true;
    final checklistRaw = (json['checklistItems'] as List?) ?? const [];
    final imageRaw = (json['imagePaths'] as List?) ?? const [];

    String migratedContent = rawContent;

    if (migratedContent.isEmpty && isChecklist && checklistRaw.isNotEmpty) {
      final checklistText = checklistRaw
          .map((e) => (e is Map ? (e['text'] ?? '').toString() : ''))
          .where((t) => t.isNotEmpty)
          .join('\n• ');
      if (checklistText.isNotEmpty) {
        migratedContent = '• $checklistText';
      }
    }

    if (imageRaw.isNotEmpty) {
      final imageText = '[${imageRaw.length} image attachment(s)]';
      migratedContent = migratedContent.isEmpty
          ? imageText
          : '$migratedContent\n\n$imageText';
    }

    return _NoteItem(
      id: json['id'].toString(),
      title: (json['title'] ?? '').toString(),
      content: migratedContent,
      updatedAt: DateTime.tryParse(json['updatedAt']?.toString() ?? '') ??
          DateTime.now(),
      isPinned: json['isPinned'] == true,
      folder: (json['folder'] ?? '').toString(),
    );
  }
}
