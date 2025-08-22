import 'package:flutter/material.dart';
import 'package:flutter_svg/svg.dart';
import 'package:notes/components/cardlist.dart';
import 'package:notes/components/folders.dart';
import 'package:notes/components/notes.dart';
import 'package:notes/helper/db.dart';
import 'package:notes/pages/noteedit.dart';

class FolderNotesPage extends StatefulWidget {
  final Folders folder;

  const FolderNotesPage({super.key, required this.folder});

  @override
  State<FolderNotesPage> createState() => _FolderNotesPageState();
}

class _FolderNotesPageState extends State<FolderNotesPage> {
  late Future<void> _loadNotesFuture;
  void _editNote(Notes note, BuildContext context) {
    // Navigate to the Noteedit page with the selected note
    // This will allow the user to edit the note
    Navigator.push(
      context,
      MaterialPageRoute(builder: (context) => Noteedit(note: note)),
    );
  }

  void _deleteNote(Notes note, BuildContext context) {
    final scaffoldMessenger = ScaffoldMessenger.of(context);
    LocalDatabaseService()
        .permanentDeleteNote(note)
        .then((_) {
          _loadNotes();
          scaffoldMessenger.showSnackBar(
            SnackBar(content: Text('"${note.title}" was permanently deleted.')),
          );
        })
        .catchError((error) {
          scaffoldMessenger.showSnackBar(
            SnackBar(content: Text('Error permanently deleting note: $error')),
          );
        });
  }

  void _archiveNote(Notes note, BuildContext context) {
    final scaffoldMessenger = ScaffoldMessenger.of(context);
    LocalDatabaseService()
        .archiveNote(note)
        .then((_) {
          _loadNotes();
          scaffoldMessenger.showSnackBar(
            SnackBar(content: Text('"${note.title}" was archived.')),
          );
        })
        .catchError((error) {
          scaffoldMessenger.showSnackBar(
            SnackBar(content: Text('Error archiving note: $error')),
          );
        });
  }

  List<Notes> _notes = [];

  @override
  void initState() {
    super.initState();
    _loadNotesFuture = _loadNotes();
  }

  Future<void> _loadNotes() async {
    try {
      final notes = await LocalDatabaseService().getNotesByFolder(
        widget.folder.id!,
      );
      if (mounted) {
        setState(() {
          _notes = notes;
        });
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error loading notes: $e')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(widget.folder.name)),
      body: FutureBuilder(
        future: _loadNotesFuture,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          } else if (snapshot.hasError) {
            return Center(child: Text('Error: ${snapshot.error}'));
          } else if (_notes.isEmpty) {
            return Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  SvgPicture.asset(
                    'assets/images/empty_notes.svg',
                    width: 100,
                    height: 100,
                  ),
                  const SizedBox(height: 20),
                  const Text(
                    'No notes in this folder yet. Tap the + button to create one!',
                  ),
                ],
              ),
            );
          } else {
            return ListView.builder(
              itemCount: _notes.length,
              itemBuilder: (context, index) {
                final note = _notes[index];
                return Cardlist(
                  note: note,
                  onEdit: () => _editNote(note, context),
                  onDelete: () => _deleteNote(note, context),
                  onTogglePin: () async {
                    final updatedNote = note.copyWith(isPinned: !note.isPinned);
                    await LocalDatabaseService().updateNote(updatedNote);
                    _loadNotes();
                  },
                  onArchive: () => _archiveNote(note, context),
                  selectedColor: note.color, // Default color if null
                );
                // return ListTile(
                //   title: Text(note.title),
                //   subtitle: Text(note.description),
                // );
              },
            );
          }
        },
      ),
    );
  }
}
