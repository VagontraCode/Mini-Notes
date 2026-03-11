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
import 'package:flutter_localization/flutter_localization.dart';
import 'package:notes/helper/language_provider.dart';
import 'package:notes/pages/settings.dart';
import 'package:local_auth/local_auth.dart';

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
    String newFolderName = folder.name;
    Color newFolderColor = folder.color;
    final TextEditingController folderNameController = TextEditingController(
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
              controller: folderNameController,
              onChanged: (text) {
                newFolderName = text;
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
                            newFolderColor = color;
                          });
                        },
                        style: ElevatedButton.styleFrom(
                          backgroundColor: color,
                          foregroundColor: Colors.white,
                          shape: CircleBorder(),
                        ),
                        child: newFolderColor == color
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
                    name: newFolderName,
                    color: newFolderColor,
                  ),
                );
                if (context.mounted) {
                  _loadFolders();
                  Navigator.pop(context);
                  _showSnackBar('Folder "${folder.name}" was updated');
                }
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
    if (note != null && note.isLocked) {
      final LocalAuthentication auth = LocalAuthentication();
      try {
        final bool didAuthenticate = await auth.authenticate(
          localizedReason: 'Please authenticate to open this locked note',
        );
        if (!didAuthenticate) return;
      } catch (e) {
        _showSnackBar('Authentication failed');
        return;
      }
    }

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
            Text(AppLocale.noNotes.getString(context)),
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
    if (_isLoading) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const CircularProgressIndicator(),
            const SizedBox(height: 16),
            Text(
              'Loading your folders...',
              style: TextStyle(color: Colors.grey[600], fontSize: 14),
            ),
          ],
        ),
      );
    }

    if (_filteredFolders.isEmpty) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.folder_open_outlined, size: 64, color: Colors.grey[300]),
            const SizedBox(height: 16),
            Text(
              _searchQuery.isEmpty
                  ? 'No folders yet\nTap the + button to create one!'
                  : 'No folders found for "$_searchQuery"',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 16,
                color: Colors.grey[600],
                height: 1.4,
              ),
            ),
          ],
        ),
      );
    }

    return Padding(
      padding: const EdgeInsets.all(16),
      child: GridView.builder(
        gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: 2,
          mainAxisSpacing: 16,
          crossAxisSpacing: 16,
          childAspectRatio: 1.1,
        ),
        itemCount: _filteredFolders.length,
        itemBuilder: (context, index) {
          final folder = _filteredFolders[index];
          return GestureDetector(
            onTap: () => _navigateToFolderNotes(folder),
            onLongPress: () => _showFolderOptions(folder),
            child: Container(
              decoration: BoxDecoration(
                color: folder.color,
                borderRadius: BorderRadius.circular(20),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withOpacity(0.1),
                    blurRadius: 12,
                    offset: const Offset(0, 4),
                  ),
                ],
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [
                    folder.color,
                    Color.lerp(folder.color, Colors.black, 0.1)!,
                  ],
                ),
              ),
              child: Stack(
                children: [
                  // Decorative corner element
                  Positioned(
                    top: -10,
                    right: -10,
                    child: Icon(
                      Icons.folder_rounded,
                      size: 60,
                      color: Colors.white.withOpacity(0.15),
                    ),
                  ),

                  // Folder content
                  Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        // Folder icon
                        Container(
                          padding: const EdgeInsets.all(8),
                          decoration: BoxDecoration(
                            color: Colors.white.withOpacity(0.2),
                            shape: BoxShape.circle,
                          ),
                          child: Icon(
                            Icons.folder_rounded,
                            color: Colors.white,
                            size: 24,
                          ),
                        ),

                        const Spacer(),

                        // Folder name
                        Text(
                          folder.name,
                          style: const TextStyle(
                            fontWeight: FontWeight.w600,
                            fontSize: 16,
                            color: Colors.white,
                            height: 1.3,
                          ),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        ),

                        const SizedBox(height: 4),

                        // Item count (optional - you might need to fetch this)
                        FutureBuilder<int>(
                          future: _getFolderNoteCount(folder.id),
                          builder: (context, snapshot) {
                            final count = snapshot.data ?? 0;
                            return Text(
                              '$count ${count == 1 ? 'note' : 'notes'}',
                              style: TextStyle(
                                fontSize: 12,
                                color: Colors.white.withOpacity(0.8),
                              ),
                            );
                          },
                        ),
                      ],
                    ),
                  ),

                  // Long press indicator
                  Positioned(
                    top: 12,
                    right: 12,
                    child: AnimatedOpacity(
                      opacity: 0.6,
                      duration: const Duration(milliseconds: 200),
                      child: Icon(
                        Icons.more_vert_rounded,
                        size: 16,
                        color: Colors.white.withOpacity(0.7),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  // Helper method to get note count for each folder
  Future<int> _getFolderNoteCount(int? folderId) async {
    if (folderId == null) return 0;
    try {
      final notes = await LocalDatabaseService().getNotes();
      return notes.where((note) => note.folderId == folderId).length;
    } catch (e) {
      return 0;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Theme.of(context).colorScheme.surface,
      appBar: AppBar(
        backgroundColor: Theme.of(context).colorScheme.surface,
        title: Text(
          AppLocale.title.getString(context),
          style: const TextStyle(
            fontWeight: FontWeight.bold,
            fontFamily: 'Quicksand',
            color: Colors.teal,
            fontSize: 24,
          ),
        ),
        centerTitle: false,
        elevation: 0,
        iconTheme: const IconThemeData(color: Colors.black),
        actions: [
          IconButton(
            icon: const Icon(Icons.settings_outlined),
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute(builder: (context) => const SettingsPage()),
              );
            },
            color: Colors.teal,
          ),
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: _initializeData,
            color: Colors.teal,
          ),
        ],
        bottom: TabBar(
          controller: _tabController,
          tabs: [
            Tab(text: AppLocale.allNotes.getString(context)),
            Tab(text: AppLocale.folders.getString(context)),
          ],
          indicatorColor: Colors.teal[800],
          labelColor: Colors.teal[800],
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
                      hintText: AppLocale.searchHint.getString(context),
                      hintStyle: const TextStyle(
                        color: Colors.grey,
                        fontFamily: 'Quicksand',
                      ),
                      filled: true,
                      fillColor: Colors.grey[200],
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 20,
                        vertical: 15,
                      ),
                      prefixIcon: const Icon(Icons.search),
                      border: const OutlineInputBorder(
                        borderRadius: BorderRadius.all(Radius.circular(10)),
                        borderSide: BorderSide.none,
                      ),
                    ),
                  ),
                ),

                // Daily Summary Widget
                if (_searchQuery.isEmpty)
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 20),
                    child: Container(
                      padding: const EdgeInsets.all(20),
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          colors: [Colors.teal.shade400, Colors.teal.shade700],
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                        ),
                        borderRadius: BorderRadius.circular(20),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.teal.withOpacity(0.3),
                            blurRadius: 10,
                            offset: const Offset(0, 4),
                          ),
                        ],
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'You have ${notes.length} notes',
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 18,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  'Keep capturing your thoughts!',
                                  style: TextStyle(
                                    color: Colors.white.withOpacity(0.8),
                                    fontSize: 13,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Container(
                            padding: const EdgeInsets.all(10),
                            decoration: BoxDecoration(
                              color: Colors.white.withOpacity(0.2),
                              shape: BoxShape.circle,
                            ),
                            child: const Icon(
                              Icons.auto_awesome,
                              color: Colors.white,
                              size: 24,
                            ),
                          ),
                        ],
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
