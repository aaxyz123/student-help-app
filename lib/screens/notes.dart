import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

class Note {
  final String id;
  final String title;
  final String content;
  final DateTime createdDate;
  final DateTime lastModified;
  final String color;

  Note({
    required this.id,
    required this.title,
    required this.content,
    required this.createdDate,
    required this.lastModified,
    this.color = '#FFD60A',
  });

  String get preview {
    return content.isEmpty 
        ? '(No additional text)' 
        : content.split('\n').first.length > 100
            ? '${content.split('\n').first.substring(0, 100)}...'
            : content.split('\n').first;
  }
}

class NotesPage extends StatefulWidget {
  const NotesPage({super.key});

  @override
  State<NotesPage> createState() => _NotesPageState();
}

class _NotesPageState extends State<NotesPage> {
  List<Note> notes = [];

  String _searchQuery = '';
  final TextEditingController _searchController = TextEditingController();

  @override
  void initState() {
    super.initState();
    fetchNotes();
  }

  Future<void> fetchNotes() async {
    final uid = FirebaseAuth.instance.currentUser!.uid;
    final snapshot = await FirebaseFirestore.instance
        .collection('notes')
        .where('uid', isEqualTo: uid)
        .get();
    setState(() {
      notes = snapshot.docs.map((doc) {
        final data = doc.data();
        return Note(
          id: doc.id,
          title: data['title'] ?? 'Untitled',
          content: data['content'] ?? '',
          createdDate: DateTime.parse(data['createdDate']),
          lastModified: DateTime.parse(data['lastModified']),
          color: data['color'] ?? '#FFD60A',
        );
      }).toList();
    });
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  List<Note> get filteredNotes {
    if (_searchQuery.isEmpty) return notes;
    return notes
        .where((note) =>
            note.title.toLowerCase().contains(_searchQuery.toLowerCase()) ||
            note.content.toLowerCase().contains(_searchQuery.toLowerCase()))
        .toList();
  }

  void _createNewNote() {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (context) => NoteEditor(
        onSave: (title, content) async {
          final uid = FirebaseAuth.instance.currentUser!.uid;
          final docRef = await FirebaseFirestore.instance.collection('notes').add({
            'uid': uid,
            'title': title.isEmpty ? 'New Note' : title,
            'content': content,
            'createdDate': DateTime.now().toString(),
            'lastModified': DateTime.now().toString(),
            'color': '#FFD60A',
          });
          final newNote = Note(
            id: docRef.id,
            title: title.isEmpty ? 'New Note' : title,
            content: content,
            createdDate: DateTime.now(),
            lastModified: DateTime.now(),
          );
          setState(() {
            notes.insert(0, newNote);
          });
          Navigator.pop(context);
        },
      ),
    );
  }

  void _editNote(Note note) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (context) => NoteEditor(
        initialTitle: note.title,
        initialContent: note.content,
        onSave: (title, content) async {
          await FirebaseFirestore.instance.collection('notes').doc(note.id).update({
            'title': title.isEmpty ? 'New Note' : title,
            'content': content,
            'lastModified': DateTime.now().toString(),
          });
          setState(() {
            final index = notes.indexWhere((n) => n.id == note.id);
            notes[index] = Note(
              id: note.id,
              title: title.isEmpty ? 'New Note' : title,
              content: content,
              createdDate: note.createdDate,
              lastModified: DateTime.now(),
              color: note.color,
            );
          });
          Navigator.pop(context);
        },
      ),
    );
  }

  void _deleteNote(Note note) async {
    await FirebaseFirestore.instance.collection('notes').doc(note.id).delete();
    setState(() {
      notes.removeWhere((n) => n.id == note.id);
    });
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: const Text('Note deleted'),
        action: SnackBarAction(
          label: 'Undo',
          onPressed: () async {
            await FirebaseFirestore.instance.collection('notes').doc(note.id).set({
              'uid': FirebaseAuth.instance.currentUser!.uid,
              'title': note.title,
              'content': note.content,
              'createdDate': note.createdDate.toString(),
              'lastModified': note.lastModified.toString(),
              'color': note.color,
            });
            setState(() {
              notes.add(note);
            });
          },
        ),
      ),
    );
  }

  void _showAnxietyHelp(BuildContext context) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Breathing Exercise'),
        content: const Text(
          'Take a deep breath in for 4 seconds, hold for 4 seconds, and exhale for 4 seconds. Repeat this cycle 4 times to help calm your mind and reduce anxiety.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('OK'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cardColor = theme.cardColor;
    final borderColor = theme.dividerColor;
    final noteTextColor = theme.textTheme.bodyLarge?.color ?? Colors.black;
    final secondaryTextColor = theme.textTheme.bodyMedium?.color ?? Colors.grey;

    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
      floatingActionButton: FloatingActionButton(
        onPressed: () => _showAnxietyHelp(context),
        child: const Icon(Icons.healing),
        tooltip: 'Anxiety Help',
      ),
      body: CustomScrollView(
        slivers: [
          // App Bar
          SliverAppBar(
            floating: true,
            snap: true,
            backgroundColor: theme.appBarTheme.backgroundColor,
            elevation: 0,
            title: Text(
              'Notes',
              style: theme.textTheme.headlineLarge?.copyWith(
                color: theme.textTheme.headlineLarge?.color,
                fontSize: 32,
                fontWeight: FontWeight.bold,
              ),
            ),
            actions: [
              Padding(
                padding: const EdgeInsets.only(right: 16),
                child: Center(
                  child: Container(
                    width: 36,
                    height: 36,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: theme.colorScheme.surfaceVariant,
                    ),
                    child: Material(
                      color: Colors.transparent,
                      child: InkWell(
                        onTap: _createNewNote,
                        borderRadius: BorderRadius.circular(18),
                        child: Icon(
                          Icons.plus_one,
                          size: 20,
                          color: theme.iconTheme.color,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
          // Search Bar
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              child: TextField(
                controller: _searchController,
                onChanged: (value) {
                  setState(() {
                    _searchQuery = value;
                  });
                },
                decoration: InputDecoration(
                  hintText: 'Search',
                  hintStyle: TextStyle(color: theme.hintColor),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(10),
                    borderSide: BorderSide(color: borderColor),
                  ),
                  prefixIcon: Icon(Icons.search, color: theme.iconTheme.color?.withOpacity(0.7)),
                  suffixIcon: _searchQuery.isNotEmpty
                      ? IconButton(
                          icon: const Icon(Icons.close),
                          onPressed: () {
                            _searchController.clear();
                            setState(() {
                              _searchQuery = '';
                            });
                          },
                        )
                      : null,
                  contentPadding: const EdgeInsets.symmetric(vertical: 12),
                ),
              ),
            ),
          ),
          // Notes List
          if (filteredNotes.isEmpty)
            SliverFillRemaining(
              child: Center(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(
                      Icons.note_outlined,
                      size: 64,
                      color: theme.iconTheme.color?.withOpacity(0.5),
                    ),
                    const SizedBox(height: 16),
                    Text(
                      _searchQuery.isEmpty ? 'No Notes' : 'No matching notes',
                      style: theme.textTheme.titleMedium?.copyWith(
                        color: secondaryTextColor,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      _searchQuery.isEmpty
                          ? 'Create a new note to get started'
                          : 'Try a different search',
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: secondaryTextColor,
                      ),
                    ),
                  ],
                ),
              ),
            )
          else
            SliverPadding(
              padding: const EdgeInsets.symmetric(horizontal: 8),
              sliver: SliverList(
                delegate: SliverChildBuilderDelegate(
                  (context, index) {
                    final note = filteredNotes[index];
                    return Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
                      child: InkWell(
                        onTap: () => _editNote(note),
                        borderRadius: BorderRadius.circular(12),
                        child: Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: cardColor,
                            border: Border.all(color: borderColor),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              // Title and Delete Button
                              Row(
                                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                children: [
                                  Expanded(
                                    child: Text(
                                      note.title,
                                      style: TextStyle(
                                        fontSize: 18,
                                        fontWeight: FontWeight.w600,
                                        color: noteTextColor,
                                      ),
                                      maxLines: 2,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ),
                                  PopupMenuButton(
                                    itemBuilder: (context) => [
                                      PopupMenuItem(
                                        child: const Text('Delete'),
                                        onTap: () => _deleteNote(note),
                                      ),
                                    ],
                                    icon: Icon(
                                      Icons.more_vert,
                                      color: theme.iconTheme.color?.withOpacity(0.7),
                                      size: 20,
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 8),
                              // Preview Text
                              Text(
                                note.preview,
                                style: TextStyle(
                                  fontSize: 14,
                                  color: secondaryTextColor,
                                  height: 1.4,
                                ),
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                              ),
                              const SizedBox(height: 12),
                              // Date
                              Text(
                                DateFormat('MMM d, yyyy • h:mm a')
                                    .format(note.lastModified),
                                style: TextStyle(
                                  fontSize: 12,
                                  color: secondaryTextColor,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    );
                  },
                  childCount: filteredNotes.length,
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class NoteEditor extends StatefulWidget {
  final String initialTitle;
  final String initialContent;
  final Function(String title, String content) onSave;

  const NoteEditor({
    Key? key,
    this.initialTitle = '',
    this.initialContent = '',
    required this.onSave,
  }) : super(key: key);

  @override
  State<NoteEditor> createState() => _NoteEditorState();
}

class _NoteEditorState extends State<NoteEditor> {
  late TextEditingController _titleController;
  late TextEditingController _contentController;

  @override
  void initState() {
    super.initState();
    _titleController = TextEditingController(text: widget.initialTitle);
    _contentController = TextEditingController(text: widget.initialContent);
  }

  @override
  void dispose() {
    _titleController.dispose();
    _contentController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.9,
      minChildSize: 0.5,
      maxChildSize: 0.95,
      builder: (context, scrollController) {
        return Container(
          decoration: BoxDecoration(
            color: theme.dialogBackgroundColor,
            borderRadius: const BorderRadius.only(
              topLeft: Radius.circular(20),
              topRight: Radius.circular(20),
            ),
          ),
          child: Column(
            children: [
              // Handle Bar
              Container(
                height: 5,
                width: 40,
                margin: const EdgeInsets.only(top: 12),
                decoration: BoxDecoration(
                  color: theme.dividerColor,
                  borderRadius: BorderRadius.circular(3),
                ),
              ),
              // Header
              Padding(
                padding: const EdgeInsets.all(16),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      widget.initialTitle.isEmpty ? 'New Note' : 'Edit Note',
                      style: const TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    GestureDetector(
                      onTap: () {
                        widget.onSave(
                          _titleController.text,
                          _contentController.text,
                        );
                      },
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 8,
                        ),
                        decoration: BoxDecoration(
                          color: theme.colorScheme.primary,
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          'Done',
                          style: TextStyle(
                            color: theme.colorScheme.onPrimary,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: SingleChildScrollView(
                  controller: scrollController,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        // Title Input
                        TextField(
                          controller: _titleController,
                          decoration: InputDecoration(
                            hintText: 'Title',
                            hintStyle: theme.textTheme.bodyLarge?.copyWith(
                              color: theme.textTheme.bodyLarge?.color?.withOpacity(0.6),
                              fontSize: 20,
                              fontWeight: FontWeight.w600,
                            ),
                            border: InputBorder.none,
                            contentPadding: EdgeInsets.zero,
                          ),
                          style: const TextStyle(
                            fontSize: 20,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: 12),
                        // Content Input
                        TextField(
                          controller: _contentController,
                          decoration: InputDecoration(
                            hintText: 'Start typing...',
                            hintStyle: theme.textTheme.bodyMedium?.copyWith(
                              fontSize: 16,
                              color: theme.textTheme.bodyMedium?.color?.withOpacity(0.6),
                            ),
                            border: InputBorder.none,
                            contentPadding: EdgeInsets.zero,
                          ),
                          style: const TextStyle(
                            fontSize: 16,
                            height: 1.6,
                          ),
                          maxLines: null,
                        ),
                        const SizedBox(height: 32),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}