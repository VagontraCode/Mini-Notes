import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_quill/flutter_quill.dart';
import 'package:notes/colors.dart'; // Your AppColors
import 'package:notes/components/folders.dart';
import 'package:notes/components/notes.dart';
import 'package:notes/helper/db.dart';
import 'package:share_plus/share_plus.dart';

class Noteedit extends StatefulWidget {
  final Notes? note;
  const Noteedit({super.key, this.note});

  @override
  State<Noteedit> createState() => _NoteeditState();
}

class _NoteeditState extends State<Noteedit> {
  late final QuillController _quillController;
  final TextEditingController _titleController = TextEditingController();
  final LocalDatabaseService _dbService = LocalDatabaseService();

  // State
  Color _selectedColor = Colors.white;
  List<Folders> _folders = [];
  Folders? _selectedFolder;
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _quillController = QuillController.basic();
    _loadInitialData();
  }

  // --- DATA HANDLING LOGIC (All your original logic is preserved) ---

  Future<void> _loadInitialData() async {
    await _loadFolders();
    _initializeNoteData();
    if (mounted) {
      setState(() => _isLoading = false);
    }
  }

  Future<void> _loadFolders() async {
    try {
      final loadedFolders = await _dbService.getFolders();
      if (mounted) {
        _folders = loadedFolders;
        // Ensure a default folder is selected if none is set
        if (_folders.isNotEmpty && _selectedFolder == null) {
          _selectedFolder = _folders.first;
        }
      }
    } catch (e) {
      _showErrorSnackBar('Failed to load folders');
    }
  }

  void _initializeNoteData() {
    if (widget.note != null) {
      _titleController.text = widget.note!.title;
      _selectedColor = widget.note!.color;

      try {
        final descriptionJson = jsonDecode(widget.note!.description);
        _quillController.document = Document.fromJson(descriptionJson);
      } catch (e) {
        _quillController.document = Document()
          ..insert(0, widget.note!.description);
      }

      if (widget.note!.folderId != null) {
        _selectedFolder = _folders.firstWhere(
          (f) => f.id == widget.note!.folderId,
          orElse: () => _folders.isNotEmpty ? _folders.first : _folders.first,
        );
      }
    } else if (_folders.isNotEmpty) {
      // Default to the first folder for new notes
      _selectedFolder = _folders.first;
    }
  }

  Future<bool> _saveNote() async {
    // Don't save if both title and description are empty
    if (_titleController.text.isEmpty && _quillController.document.isEmpty()) {
      return true;
    }

    try {
      final note = Notes(
        id: widget.note?.id,
        title: _titleController.text.trim(),
        description: jsonEncode(_quillController.document.toDelta().toJson()),
        color: _selectedColor,
        folderId: _selectedFolder?.id,
        createdAt: widget.note?.createdAt ?? DateTime.now(),
        updatedAt: DateTime.now(),
      );

      if (widget.note == null) {
        await _dbService.addNote(note);
      } else {
        await _dbService.updateNote(note);
      }
      return true;
    } catch (e) {
      _showErrorSnackBar('Failed to save note');
      return false;
    }
  }

  Future<void> _shareNote() async {
    try {
      final title = _titleController.text;
      final content = _quillController.document.toPlainText();
      await Share.share('$title\n\n$content', subject: title);
    } catch (e) {
      _showErrorSnackBar('Failed to share note');
    }
  }

  void _showErrorSnackBar(String message) {
    if (mounted) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(message)));
    }
  }

  @override
  void dispose() {
    _quillController.dispose();
    _titleController.dispose();
    super.dispose();
  }

  // --- UI HELPER METHODS (New modern UI components) ---

  void _showColorPickerBottomSheet() {
    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (context) => Padding(
        padding: const EdgeInsets.all(20.0),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Note Color', style: Theme.of(context).textTheme.titleLarge),
            const SizedBox(height: 20),
            Wrap(
              spacing: 15,
              runSpacing: 15,
              children: AppColors.noteColors.map((color) {
                return GestureDetector(
                  onTap: () {
                    setState(() => _selectedColor = color);
                    Navigator.pop(context);
                  },
                  child: Container(
                    width: 45,
                    height: 45,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: color,
                      border: Border.all(color: Colors.black.withOpacity(0.1)),
                    ),
                    child: _selectedColor == color
                        ? const Icon(Icons.check, color: Colors.black)
                        : null,
                  ),
                );
              }).toList(),
            ),
            const SizedBox(height: 20),
          ],
        ),
      ),
    );
  }

  void _showFolderPickerBottomSheet() {
    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (context) => Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Padding(
            padding: const EdgeInsets.all(20.0),
            child: Text(
              'Select Folder',
              style: Theme.of(context).textTheme.titleLarge,
            ),
          ),
          Expanded(
            child: ListView.builder(
              itemCount: _folders.length,
              itemBuilder: (context, index) {
                final folder = _folders[index];
                return ListTile(
                  leading: Icon(
                    Icons.folder_outlined,
                    color: _selectedFolder?.id == folder.id
                        ? Theme.of(context).primaryColor
                        : Colors.grey,
                  ),
                  title: Text(folder.name),
                  onTap: () {
                    setState(() => _selectedFolder = folder);
                    Navigator.pop(context);
                  },
                  trailing: _selectedFolder?.id == folder.id
                      ? const Icon(Icons.check, color: Colors.blue)
                      : null,
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  // --- BUILD METHOD (Completely redesigned UI) ---

  @override
  Widget build(BuildContext context) {
    // A PopScope handles the automatic saving when the user navigates back.
    return PopScope(
      canPop: false,
      onPopInvoked: (didPop) async {
        if (didPop) return;
        final shouldPop = await _saveNote();
        if (shouldPop && mounted) {
          Navigator.pop(context);
        }
      },
      child: Hero(
        tag: 'note_${widget.note?.id ?? 'new'}',
        child: Scaffold(
          backgroundColor: _selectedColor,
          appBar: AppBar(
            backgroundColor: Colors.transparent, // Make it blend with the body
            elevation: 0,
            iconTheme: const IconThemeData(color: Colors.black),
            actions: [
              // "More" menu for a cleaner look
              PopupMenuButton<String>(
                onSelected: (value) {
                  if (value == 'color') _showColorPickerBottomSheet();
                  if (value == 'folder') _showFolderPickerBottomSheet();
                  if (value == 'share') _shareNote();
                },
                itemBuilder: (context) => [
                  const PopupMenuItem(
                    value: 'color',
                    child: ListTile(
                      leading: Icon(Icons.color_lens_outlined),
                      title: Text('Change Color'),
                    ),
                  ),
                  const PopupMenuItem(
                    value: 'folder',
                    child: ListTile(
                      leading: Icon(Icons.folder_open_outlined),
                      title: Text('Select Folder'),
                    ),
                  ),
                  const PopupMenuItem(
                    value: 'share',
                    child: ListTile(
                      leading: Icon(Icons.share_outlined),
                      title: Text('Share Note'),
                    ),
                  ),
                ],
              ),
            ],
          ),
          body: _isLoading
              ? const Center(child: CircularProgressIndicator())
              : Column(
                  children: [
                    // --- Main Content Area ---
                    Expanded(
                      child: SingleChildScrollView(
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 20.0),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              // Title Field
                              TextField(
                                controller: _titleController,
                                decoration: const InputDecoration(
                                  border: InputBorder.none,
                                  hintText: 'Title',
                                  hintStyle: TextStyle(color: Colors.black38),
                                ),
                                style: const TextStyle(
                                  fontSize: 28,
                                  fontWeight: FontWeight.bold,
                                ),
                                maxLines: null, // Allow multiline titles
                              ),
                              const SizedBox(height: 10),

                              // Folder Display/Selector
                              if (_selectedFolder != null)
                                ActionChip(
                                  avatar: const Icon(
                                    Icons.folder_outlined,
                                    size: 16,
                                  ),
                                  label: Text(_selectedFolder!.name),
                                  onPressed: _showFolderPickerBottomSheet,
                                  backgroundColor: Colors.black.withOpacity(
                                    0.05,
                                  ),
                                ),

                              // Rich Text Editor
                              QuillEditor.basic(
                                config: const QuillEditorConfig(
                                  autoFocus:
                                      true, // Don't autofocus to allow title editing first
                                  expands:
                                      false, // Important for SingleChildScrollView
                                  padding: EdgeInsets.only(top: 16),
                                  scrollable: false, // Let the parent scroll
                                ),
                                controller: _quillController,
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                    // --- Bottom Toolbar ---
                    Container(
                      decoration: BoxDecoration(
                        color: _selectedColor,
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withOpacity(0.1),
                            spreadRadius: 1,
                            blurRadius: 5,
                            offset: const Offset(0, -3),
                          ),
                        ],
                      ),
                      child: SafeArea(
                        top: false, // Only apply safe area to the bottom
                        child: QuillSimpleToolbar(
                          config: QuillSimpleToolbarConfig(
                            toolbarSize: 24,
                            toolbarIconCrossAlignment: WrapCrossAlignment.start,
                            showAlignmentButtons: true,
                            showSubscript: false,
                            showSuperscript: false,
                            toolbarIconAlignment: WrapAlignment.center,
                            toolbarSectionSpacing: 4,
                            showSearchButton: false,
                            showQuote: false,
                            showCodeBlock: false,
                            showFontSize: true,
                            showIndent: false,
                            showColorButton: false,
                            showBackgroundColorButton: false,
                            showCenterAlignment: false,
                            showJustifyAlignment: false,
                            showLeftAlignment: false,
                            showRightAlignment: false,
                            showListBullets: false,
                            showListNumbers: false,
                            showRedo: true,
                            showUndo: true,
                            showHeaderStyle: false,
                            showInlineCode: false,
                          ),
                          controller: _quillController,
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
