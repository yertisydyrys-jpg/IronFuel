import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/note_item.dart';

class NotesScreen extends StatefulWidget {
  const NotesScreen({super.key});

  @override
  State<NotesScreen> createState() => _NotesScreenState();
}

class _NotesScreenState extends State<NotesScreen> {
  final _newNoteController = TextEditingController();

  List<NoteItem> _notes = [];
  bool _isLoadingNotes = true;

  @override
  void initState() {
    super.initState();
    _loadNotes();
  }

  @override
  void dispose() {
    _newNoteController.dispose();
    super.dispose();
  }

  Future<void> _loadNotes() async {
    final prefs = await SharedPreferences.getInstance();
    final savedNotes = prefs.getString('notes_list');

    final notes = savedNotes == null
        ? <NoteItem>[]
        : (jsonDecode(savedNotes) as List<dynamic>)
              .map(
                (item) =>
                    NoteItem.fromJson(Map<String, dynamic>.from(item as Map)),
              )
              .toList();

    if (!mounted) return;

    setState(() {
      _notes = notes;
      _isLoadingNotes = false;
    });
  }

  Future<void> _persistNotes() async {
    final json = jsonEncode(_notes.map((note) => note.toJson()).toList());
    final prefs = await SharedPreferences.getInstance();
    final saved = await prefs.setString('notes_list', json);

    if (!saved) {
      throw StateError('Could not save the notes.');
    }
  }

  Future<void> _addNote() async {
    final title = _newNoteController.text.trim();
    if (title.isEmpty) return;

    final now = DateTime.now();
    final note = NoteItem(
      id: now.microsecondsSinceEpoch.toString(),
      title: title,
      dateText: now.toLocal().toString().split(' ').first,
      isCompleted: false,
    );

    setState(() {
      _notes.insert(0, note);
      _newNoteController.clear();
    });

    await _persistNotes();
  }

  Future<void> _toggleNote(int index, bool isCompleted) async {
    final note = _notes[index];

    setState(() {
      _notes[index] = NoteItem(
        id: note.id,
        title: note.title,
        dateText: note.dateText,
        isCompleted: isCompleted,
      );
    });

    await _persistNotes();
  }

  Future<void> _deleteNote(int index) async {
    setState(() {
      _notes.removeAt(index);
    });

    await _persistNotes();
  }

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        TextField(
          controller: _newNoteController,
          decoration: InputDecoration(
            labelText: 'New note',
            suffixIcon: IconButton(
              icon: const Icon(Icons.add),
              onPressed: _addNote,
            ),
          ),
          onSubmitted: (_) => _addNote(),
        ),
        const SizedBox(height: 8),
        if (_isLoadingNotes)
          const LinearProgressIndicator()
        else
          ...List.generate(_notes.length, (index) {
            final note = _notes[index];

            return ListTile(
              contentPadding: EdgeInsets.zero,
              leading: Checkbox(
                value: note.isCompleted,
                onChanged: (value) async {
                  if (value != null) {
                    await _toggleNote(index, value);
                  }
                },
              ),
              title: Text(
                note.title,
                style: TextStyle(
                  decoration: note.isCompleted
                      ? TextDecoration.lineThrough
                      : null,
                ),
              ),
              subtitle: Text(note.dateText),
              trailing: IconButton(
                icon: const Icon(Icons.delete_outline),
                onPressed: () async {
                  await _deleteNote(index);
                },
              ),
            );
          }),
      ],
    );
  }
}
