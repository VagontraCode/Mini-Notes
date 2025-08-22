import 'package:flutter/material.dart';
import 'package:flutter_staggered_grid_view/flutter_staggered_grid_view.dart';
import 'package:flutter_svg/svg.dart';
import 'package:notes/components/cardlist.dart';
import 'package:notes/components/folders.dart';
import 'package:notes/components/notes.dart';
import 'package:notes/helper/db.dart';
import 'package:notes/pages/foldernotes.dart';
import 'package:notes/pages/noteedit.dart';
import 'package:notes/components/foldercreationdialog.dart';

enum NoteSortOption {
  createdAtDesc,
  createdAtAsc,
  updatedAtDesc,
  updatedAtAsc,
  titleAsc,
  titleDesc,
}

class HomePage extends StatefulWidget {
  const HomePage({super.key});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage>
    with SingleTickerProviderStateMixin {
  late final TabController _tabController;
  List<Notes> notes = [];
  List<Folders> folders = [];
  bool _isLoading = true;
  String _searchQuery = '';
  final NoteSortOption _sortOption = NoteSortOption.updatedAtDesc;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
    _tabController.addListener(() {
      setState(() {
        // Update the state when the tab changes
      });
    });
    _initializeData();
  }

  Future<void> _initializeData() async {
    await _loadFolders();
    await _loadNotes();
    await _checkAndInitializeDefaultFolders();
  }

  Future<void> _loadFolders() async {
    try {
      final loadedFolders = await LocalDatabaseService().getFolders();
      if (mounted) {
        setState(() => folders = loadedFolders);
      }
    } catch (e) {
      if (mounted) _showSnackBar('Failed to load folders');
    }
  }

  void _showEditFolderDialog(Folders folder) {
    String _newFolderName = folder.name;
    Color _newFolderColor = folder.color;
    final TextEditingController _folderNameController = TextEditingController(
      text: folder.name,
    );

    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('Edit Folder'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              decoration: InputDecoration(
                labelText: 'Folder Name',
                border: OutlineInputBorder(),
              ),
              controller: _folderNameController,
              onChanged: (text) {
                _newFolderName = text;
              },
            ),
            SizedBox(height: 16),
            Row(
              children: [
                Text('Folder Color:'),
                SizedBox(width: 8),
                Wrap(
                  spacing: 8,
                  children: [
                    for (final color in [
                      Colors.red,
                      Colors.blue,
                      Colors.green,
                      Colors.yellow,
                      Colors.purple,
                    ])
                      ElevatedButton(
                        onPressed: () {
                          setState(() {
                            _newFolderColor = color;
                          });
                        },
                        style: ElevatedButton.styleFrom(
                          backgroundColor: color,
                          foregroundColor: Colors.white,
                          shape: CircleBorder(),
                        ),
                        child: _newFolderColor == color
                            ? Icon(Icons.check, color: Colors.white)
                            : null,
                      ),
                  ],
                ),
              ],
            ),
          ],
        ),
        actions: [
          TextButton(
            child: Text('Cancel'),
            onPressed: () {
              Navigator.pop(context);
            },
          ),
          TextButton(
            child: Text('Save'),
            onPressed: () async {
              try {
                await LocalDatabaseService().updateFolder(
                  Folders(
                    id: folder.id,
                    name: _newFolderName,
                    color: _newFolderColor,
                  ),
                );
                _loadFolders();
                Navigator.pop(context);
                _showSnackBar('Folder "${folder.name}" was updated');
              } catch (e) {
                _showSnackBar('Failed to update folder');
              }
            },
          ),
        ],
      ),
    );
  }

  Future<void> _checkAndInitializeDefaultFolders() async {
    try {
      if (folders.isEmpty) {
        await LocalDatabaseService().initializeDefaultFolders();
        final loadedFolders = await LocalDatabaseService().getFolders();
        if (mounted) {
          setState(() => folders = loadedFolders);
        }
      }
    } catch (e) {
      if (mounted) _showSnackBar('Failed to initialize default folders');
    }
  }

  Future<void> _loadNotes() async {
    if (mounted) setState(() => _isLoading = true);

    try {
      final loadedNotes = await LocalDatabaseService().getNotes();
      if (mounted) {
        setState(() {
          notes = loadedNotes;
          _isLoading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() => _isLoading = false);
        _showSnackBar('Failed to load notes');
      }
    }
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  Future<void> _navigateAndRefresh({Notes? note}) async {
    await Navigator.push(
      context,
      MaterialPageRoute(builder: (context) => Noteedit(note: note)),
    );
    await _loadNotes();
  }

  void _addNewFolder() async {
    final result = await showDialog<Map<String, dynamic>>(
      context: context,
      builder: (context) => FolderCreationDialog(),
    );

    if (result != null &&
        result['name'].isNotEmpty &&
        result['color'] != null) {
      try {
        final folder = Folders(name: result['name'], color: result['color']);
        await LocalDatabaseService().addFolder(folder);
        _loadFolders();
      } catch (e) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Failed to create folder: $e')));
      }
    }
  }

  Future<void> _navigateToFolderNotes(Folders folder) async {
    await Navigator.push(
      context,
      MaterialPageRoute(builder: (context) => FolderNotesPage(folder: folder)),
    );
  }

  Future<void> _deleteNote(Notes note) async {
    try {
      await LocalDatabaseService().permanentDeleteNote(note);
      _showSnackBar('"${note.title}" was permanently deleted');
      await _loadNotes();
    } catch (e) {
      _showSnackBar('Failed to permanently delete note');
    }
  }

  Future<void> _archiveNote(Notes note) async {
    try {
      await LocalDatabaseService().archiveNote(note);
      _showSnackBar('"${note.title}" was archived');
      await _loadNotes();
    } catch (e) {
      _showSnackBar('Failed to archive note');
    }
  }

  void _showSnackBar(String message) {
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(message)));
  }

  void _showFolderOptions(Folders folder) {
    // Code to show folder options goes here
    // For example, you might show a dialog with options to edit or delete the folder
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('Folder Options'),
        content: Text('What would you like to do with this folder?'),
        actions: [
          TextButton(
            child: Text('Edit'),
            onPressed: () {
              // Code to edit the folder goes here
              _showEditFolderDialog(folder);
            },
          ),
          TextButton(
            child: Text('Delete'),
            onPressed: () async {
              // Code to delete the folder goes here
              try {
                await LocalDatabaseService().deleteFolder(folder);
                Navigator.of(context).pop(); // Close the dialog
                // Optionally, you can show a snackbar or toast message
                _showSnackBar('Folder "${folder.name}" deleted');
                _loadFolders();
              } catch (e) {
                _showSnackBar('Failed to delete folder');
              }
            },
          ),
        ],
      ),
    );
  }

  List<Notes> get _filteredNotes {
    List<Notes> filtered = notes.where((note) {
      return note.title.toLowerCase().contains(_searchQuery) ||
          note.description.toLowerCase().contains(_searchQuery);
    }).toList();

    // Separate pinned and unpinned notes
    List<Notes> pinnedNotes = filtered.where((note) => note.isPinned).toList();
    List<Notes> unpinnedNotes = filtered
        .where((note) => !note.isPinned)
        .toList();

    // Sort unpinned notes based on the selected option
    switch (_sortOption) {
      case NoteSortOption.createdAtDesc:
        unpinnedNotes.sort((a, b) => b.createdAt!.compareTo(a.createdAt!));
        break;
      case NoteSortOption.createdAtAsc:
        unpinnedNotes.sort((a, b) => a.createdAt!.compareTo(b.createdAt!));
        break;
      case NoteSortOption.updatedAtDesc:
        unpinnedNotes.sort((a, b) => b.updatedAt!.compareTo(a.updatedAt!));
        break;
      case NoteSortOption.updatedAtAsc:
        unpinnedNotes.sort((a, b) => a.updatedAt!.compareTo(b.updatedAt!));
        break;
      case NoteSortOption.titleAsc:
        unpinnedNotes.sort(
          (a, b) => a.title.toLowerCase().compareTo(b.title.toLowerCase()),
        );
        break;
      case NoteSortOption.titleDesc:
        unpinnedNotes.sort(
          (a, b) => b.title.toLowerCase().compareTo(a.title.toLowerCase()),
        );
        break;
    }

    // Combine pinned and unpinned notes
    return [...pinnedNotes, ...unpinnedNotes];
  }

  List<Folders> get _filteredFolders {
    if (_searchQuery.isEmpty) return folders;
    return folders.where((folder) {
      return folder.name.toLowerCase().contains(_searchQuery);
    }).toList();
  }

  Widget _buildNotesTab() {
    if (_filteredNotes.isEmpty) {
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
            const Text('No notes yet. Tap the + button to create one!'),
          ],
        ),
      );
    }

    return MasonryGridView.count(
      padding: const EdgeInsets.all(10),
      crossAxisCount: 2,
      mainAxisSpacing: 10,
      crossAxisSpacing: 10,
      itemCount: _filteredNotes.length,
      itemBuilder: (context, index) {
        final note = _filteredNotes[index];
        return Hero(
          tag: 'note_${note.id}',
          child: Cardlist(
            onEdit: () => _navigateAndRefresh(note: note),
            onDelete: () => _deleteNote(note),
            onTogglePin: () async {
              final updatedNote = note.copyWith(isPinned: !note.isPinned);
              await LocalDatabaseService().updateNote(updatedNote);
              _loadNotes();
            },
            onArchive: () => _archiveNote(note),
            note: note,
            selectedColor: note.color,
          ),
        );
      },
    );
  }

  Widget _buildFoldersTab() {
    if (_filteredFolders.isEmpty) {
      return const Center(child: Text('No folders found'));
    }

    return Padding(
      padding: const EdgeInsets.all(10),
      child: GridView.builder(
        gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: 2,
          mainAxisSpacing: 10,
          crossAxisSpacing: 10,
        ),
        itemCount: _filteredFolders.length,
        itemBuilder: (context, index) {
          final folder = _filteredFolders[index];
          return Card(
            color: folder.color,
            elevation: 2,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
            ),
            child: InkWell(
              borderRadius: BorderRadius.circular(12),
              onTap: () => _navigateToFolderNotes(folder),
              onLongPress: () => _showFolderOptions(folder),
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Center(
                  child: Text(
                    folder.name,
                    style: const TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 16,
                      color: Colors.white,
                    ),
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFFFF8E1),
      appBar: AppBar(
        backgroundColor: const Color(0xFFFFF8E1),
        title: const Text(
          'Mini Notes',
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
        centerTitle: false,
        elevation: 0,
        iconTheme: const IconThemeData(color: Colors.black),
        actions: [
          // IconButton(
          //   icon: const Icon(Icons.person_2_rounded),
          //   onPressed: () {},
          // ),
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: _initializeData,
          ),
          // DropdownButton<NoteSortOption>(
          //   value: _sortOption,
          //   icon: const Icon(Icons.sort, color: Colors.black),
          //   underline: const SizedBox(),
          //   onChanged: (NoteSortOption? newValue) {
          //     if (newValue != null) {
          //       setState(() {
          //         _sortOption = newValue;
          //       });
          //     }
          //   },
          //   items: const <DropdownMenuItem<NoteSortOption>>[
          //     DropdownMenuItem(
          //       value: NoteSortOption.updatedAtDesc,
          //       child: Text('Modified (Newest)'),
          //     ),
          //     DropdownMenuItem(
          //       value: NoteSortOption.updatedAtAsc,
          //       child: Text('Modified (Oldest)'),
          //     ),
          //     DropdownMenuItem(
          //       value: NoteSortOption.createdAtDesc,
          //       child: Text('Created (Newest)'),
          //     ),
          //     DropdownMenuItem(
          //       value: NoteSortOption.createdAtAsc,
          //       child: Text('Created (Oldest)'),
          //     ),
          //     DropdownMenuItem(
          //       value: NoteSortOption.titleAsc,
          //       child: Text('Title (A-Z)'),
          //     ),
          //     DropdownMenuItem(
          //       value: NoteSortOption.titleDesc,
          //       child: Text('Title (Z-A)'),
          //     ),
          //   ],
          // ),
        ],
        bottom: TabBar(
          controller: _tabController,
          tabs: const [
            Tab(text: 'All Notes'),
            Tab(text: 'Folders'),
          ],
          indicatorColor: Colors.black87,
          labelColor: Colors.black,
          unselectedLabelColor: Colors.grey,
          dividerColor: Colors.transparent,
        ),
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: _tabController.index == 0
            ? _navigateAndRefresh
            : _addNewFolder,
        backgroundColor: Colors.teal[800],
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(30),
          side: const BorderSide(color: Colors.white24, width: 1),
        ),
        elevation: 0,
        child: const Icon(Icons.add, color: Colors.black),
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : Column(
              children: [
                Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 20,
                    vertical: 10,
                  ),
                  child: TextField(
                    onChanged: (value) =>
                        setState(() => _searchQuery = value.toLowerCase()),
                    decoration: InputDecoration(
                      hintText: 'Looking for a note ?',
                      hintStyle: const TextStyle(color: Colors.grey),
                      filled: true,
                      fillColor: Colors.grey[200],
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 20,
                        vertical: 15,
                      ),
                      suffixIcon: const Icon(Icons.mic, color: Colors.grey),
                      prefixIcon: const Icon(Icons.search),
                      border: const OutlineInputBorder(
                        borderRadius: BorderRadius.all(Radius.circular(10)),
                        borderSide: BorderSide.none,
                      ),
                    ),
                  ),
                ),
                Expanded(
                  child: TabBarView(
                    controller: _tabController,
                    children: [_buildNotesTab(), _buildFoldersTab()],
                  ),
                ),
              ],
            ),
    );
  }
}
