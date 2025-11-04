import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'data_provider.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

class EditStockPage extends StatefulWidget {
  @override
  State<EditStockPage> createState() => _EditStockPageState();
}

class _EditStockPageState extends State<EditStockPage> {
  final _searchController = TextEditingController();
  int? _foundIndex;
  Map<String, dynamic>? _editRow;
  final _formKey = GlobalKey<FormState>();
  List<String> _editColumns = [];
  Map<String, dynamic>? _newRow;
  bool _showAddRow = false;
  bool _showAll = false;
  List<TextEditingController> _columnControllers = [];
  String? _selectedDataset;
  List<int> _searchResults = [];
  final ScrollController _scrollController = ScrollController();

  @override
  void dispose() {
    for (var c in _columnControllers) {
      c.dispose();
    }
    _scrollController.dispose();
    super.dispose();
  }

  void _search(BuildContext context) {
    final provider = Provider.of<DataProvider>(context, listen: false);
    final query = _searchController.text.trim();
    if (query.isEmpty) return;
    final results = provider.rows.asMap().entries
      .where((entry) => entry.value.values.any((v) => v != null && v.toString().toLowerCase().contains(query.toLowerCase())))
      .map((entry) => entry.key)
      .toList();
    setState(() {
      _searchResults = results;
      _foundIndex = null;
      _editRow = null;
      _showAddRow = false;
    });
  }

  void _scanBarcode(BuildContext context) async {
    String? scanned;
    await showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('Scan Barcode'),
        content: SizedBox(
          width: 300,
          height: 300,
          child: MobileScanner(
            onDetect: (capture) {
              final barcode = capture.barcodes.first.rawValue;
              if (barcode != null && barcode.isNotEmpty) {
                scanned = barcode;
                Navigator.of(context).pop();
              }
            },
          ),
        ),
      ),
    );
    if (scanned != null) {
      _searchController.text = scanned!;
      _search(context);
    }
  }

  void _showAllRows() {
    setState(() {
      _showAll = !_showAll;
      _foundIndex = null;
      _editRow = null;
      _showAddRow = false;
    });
  }

  void _onRowTap(int index, Map<String, dynamic> row, List<String> columns) {
    setState(() {
      _foundIndex = index;
      _editRow = Map<String, dynamic>.from(row);
      _editColumns = List<String>.from(columns);
      _showAddRow = false;
      _showAll = false;
      _columnControllers = _editColumns.map((col) => TextEditingController(text: _editRow![col]?.toString() ?? '')).toList();
    });
  }

  void _save(BuildContext context) async {
    if (_formKey.currentState!.validate() && _foundIndex != null && _editRow != null) {
      _formKey.currentState!.save();
      final provider = Provider.of<DataProvider>(context, listen: false);
      final newColumns = _columnControllers.map((c) => c.text).toList();
      if (newColumns.length == provider.columns.length && !newColumns.asMap().entries.every((e) => e.value == provider.columns[e.key])) {
        await provider.updateColumns(newColumns);
      }
      await provider.updateRow(_foundIndex!, _editRow!);
      setState(() { _foundIndex = null; _editRow = null; });
      WidgetsBinding.instance.addPostFrameCallback((_) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Row updated successfully!'),
            backgroundColor: Colors.green,
            behavior: SnackBarBehavior.floating,
          ),
        );
      });
    }
  }

  Future<void> _copyDataset(BuildContext context) async {
    final provider = Provider.of<DataProvider>(context, listen: false);
    if (provider.selectedName == null) return;

    final controller = TextEditingController();
    final newName = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('Copy Dataset'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text('Copy "${provider.selectedName}" as:'),
            SizedBox(height: 16),
            TextField(
              controller: controller,
              decoration: InputDecoration(
                labelText: 'New dataset name',
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
                hintText: 'e.g., ${provider.selectedName} Copy',
              ),
              autofocus: true,
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () {
              final name = controller.text.trim();
              if (name.isNotEmpty) {
                Navigator.of(context).pop(name);
              }
            },
            child: Text('Copy'),
          ),
        ],
      ),
    );

    if (newName != null && newName.isNotEmpty) {
      if (provider.datasetNames.contains(newName)) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('A dataset with this name already exists.')),
        );
        return;
      }
      await provider.copyDataset(provider.selectedName!, newName);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Dataset copied successfully!')),
      );
    }
  }

  Future<void> _deleteDataset(BuildContext context) async {
    final provider = Provider.of<DataProvider>(context, listen: false);
    if (provider.selectedName == null) return;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('Delete Dataset'),
        content: Text('Are you sure you want to delete "${provider.selectedName}"? This action cannot be undone.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.of(context).pop(true),
            style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
            child: Text('Delete'),
          ),
        ],
      ),
    );

    if (confirmed == true) {
      await provider.deleteDataset(provider.selectedName!);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Dataset deleted successfully!')),
      );
    }
  }

  Widget _buildSectionHeader(String title, IconData icon, Color color) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 16.0),
      child: Row(
        children: [
          Container(
            padding: EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: color.withOpacity(0.1),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Icon(icon, color: color, size: 20),
          ),
          SizedBox(width: 12),
          Text(
            title,
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.bold,
              color: color,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildActionButton({
    required String text,
    required IconData icon,
    required Color color,
    required VoidCallback onPressed,
    bool expanded = true,
  }) {
    final button = Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(12),
        gradient: LinearGradient(
          colors: [color, color.withOpacity(0.8)],
        ),
        boxShadow: [
          BoxShadow(
            color: color.withOpacity(0.3),
            blurRadius: 4,
            offset: Offset(0, 2),
          ),
        ],
      ),
      child: ElevatedButton.icon(
        onPressed: onPressed,
        icon: Icon(icon, color: Colors.white, size: 20),
        label: Text(text, style: TextStyle(color: Colors.white, fontWeight: FontWeight.w600)),
        style: ElevatedButton.styleFrom(
          backgroundColor: Colors.transparent,
          shadowColor: Colors.transparent,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          padding: EdgeInsets.symmetric(vertical: 12, horizontal: 16),
        ),
      ),
    );

    return expanded ? Expanded(child: button) : button;
  }

  @override
  Widget build(BuildContext context) {
    final provider = Provider.of<DataProvider>(context);
    final theme = Theme.of(context);
    
    if (provider.datasetNames.isEmpty) {
      return Scaffold(
        appBar: AppBar(
          title: Text('Edit Stock'),
          backgroundColor: theme.colorScheme.primary,
          foregroundColor: Colors.white,
          elevation: 0,
        ),
        body: Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(Icons.folder_open, size: 64, color: Colors.grey.shade400),
              SizedBox(height: 16),
              Text(
                'No Excel datasets available',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: Colors.grey.shade600),
              ),
              SizedBox(height: 8),
              Text(
                'Please import an Excel file first',
                style: TextStyle(color: Colors.grey.shade500),
              ),
              SizedBox(height: 24),
              ElevatedButton.icon(
                onPressed: () => Navigator.pop(context),
                icon: Icon(Icons.upload_file),
                label: Text('Go to Import'),
              ),
            ],
          ),
        ),
      );
    }

    return Scaffold(
      appBar: AppBar(
        title: Text('Edit Stock'),
        backgroundColor: theme.colorScheme.primary,
        foregroundColor: Colors.white,
        elevation: 0,
        actions: [
          if (provider.selectedName != null) ...[
            IconButton(
              icon: Icon(Icons.copy),
              onPressed: () => _copyDataset(context),
              tooltip: 'Copy Dataset',
            ),
            IconButton(
              icon: Icon(Icons.delete),
              onPressed: () => _deleteDataset(context),
              tooltip: 'Delete Dataset',
            ),
          ],
        ],
      ),
      body: Container(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              theme.colorScheme.primary.withOpacity(0.05),
              Colors.white,
            ],
          ),
        ),
        child: Column(
          children: [
            // Fixed header section
            Container(
              padding: const EdgeInsets.all(16.0),
              child: Column(
                children: [
                  // Dataset Selection
                  Card(
                    elevation: 2,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                    child: Padding(
                      padding: const EdgeInsets.all(16.0),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          _buildSectionHeader('Select Dataset', Icons.folder, theme.colorScheme.primary),
                          DropdownButtonFormField<String>(
                            value: provider.selectedName,
                            decoration: InputDecoration(
                              border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                              filled: true,
                              fillColor: Colors.grey.shade50,
                            ),
                            items: provider.datasetNames.map((name) {
                              return DropdownMenuItem(
                                value: name,
                                child: Text(name),
                              );
                            }).toList(),
                            onChanged: (value) {
                              if (value != null) {
                                provider.selectDataset(value);
                                setState(() {
                                  _searchResults.clear();
                                  _foundIndex = null;
                                  _editRow = null;
                                  _showAddRow = false;
                                });
                              }
                            },
                          ),
                          if (provider.selectedName != null) ...[
                            SizedBox(height: 12),
                            Row(
                              children: [
                                Icon(Icons.info_outline, size: 16, color: Colors.grey.shade600),
                                SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    '${provider.rows.length} rows, ${provider.columns.length} columns',
                                    style: TextStyle(color: Colors.grey.shade600, fontSize: 12),
                                  ),
                                ),
                              ],
                            ),
                            if (provider.isCurrentDatasetCopy) ...[
                              SizedBox(height: 4),
                              Row(
                                children: [
                                  Icon(Icons.copy, size: 16, color: Colors.orange.shade600),
                                  SizedBox(width: 8),
                                  Expanded(
                                    child: Text(
                                      'Copy of "${provider.originalDatasetName ?? 'Unknown'}" • ${provider.changeStats['changed'] ?? 0} changes',
                                      style: TextStyle(color: Colors.orange.shade600, fontSize: 12, fontWeight: FontWeight.w500),
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ],
                        ],
                      ),
                    ),
                  ),
                  SizedBox(height: 16),
                  
                  // Search Section
                  Card(
                    elevation: 2,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                    child: Padding(
                      padding: const EdgeInsets.all(16.0),
                      child: Column(
                        children: [
                          _buildSectionHeader('Search & Actions', Icons.search, theme.colorScheme.secondary),
                          Row(
                            children: [
                              Expanded(
                                child: TextField(
                                  controller: _searchController,
                                  decoration: InputDecoration(
                                    labelText: 'Search any field',
                                    hintText: 'Enter search term...',
                                    border: OutlineInputBorder(
                                      borderRadius: BorderRadius.circular(12),
                                    ),
                                    prefixIcon: Icon(Icons.search, color: theme.colorScheme.primary),
                                    filled: true,
                                    fillColor: Colors.grey.shade50,
                                  ),
                                  onSubmitted: (_) => _search(context),
                                ),
                              ),
                              SizedBox(width: 8),
                              Container(
                                decoration: BoxDecoration(
                                  borderRadius: BorderRadius.circular(12),
                                  gradient: LinearGradient(
                                    colors: [theme.colorScheme.primary, theme.colorScheme.primary.withOpacity(0.8)],
                                  ),
                                ),
                                child: IconButton(
                                  onPressed: () => _search(context),
                                  icon: Icon(Icons.search, color: Colors.white),
                                  tooltip: 'Search',
                                ),
                              ),
                            ],
                          ),
                          SizedBox(height: 12),
                          Row(
                            children: [
                              _buildActionButton(
                                text: 'Scan Barcode',
                                icon: Icons.qr_code_scanner,
                                color: theme.colorScheme.secondary,
                                onPressed: () => _scanBarcode(context),
                              ),
                              SizedBox(width: 8),
                              _buildActionButton(
                                text: 'Add Row',
                                icon: Icons.add,
                                color: Color(0xFFFF9800),
                                onPressed: () {
                                  setState(() {
                                    _showAddRow = true;
                                    _newRow = { for (var col in provider.columns) col: '' };
                                    _foundIndex = null;
                                    _editRow = null;
                                    _showAll = false;
                                  });
                                },
                              ),
                              SizedBox(width: 8),
                              _buildActionButton(
                                text: _showAll ? 'Hide All' : 'Show All',
                                icon: _showAll ? Icons.visibility_off : Icons.visibility,
                                color: Colors.grey,
                                onPressed: _showAllRows,
                                expanded: false,
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),

            // Scrollable content section
            Expanded(
              child: SingleChildScrollView(
                controller: _scrollController,
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                child: Column(
                  children: [
                    // Add Row Form
                    if (_showAddRow && _newRow != null)
                      Card(
                        elevation: 2,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                        margin: EdgeInsets.only(bottom: 16),
                        child: Padding(
                          padding: const EdgeInsets.all(16.0),
                          child: Form(
                            key: _formKey,
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                _buildSectionHeader('Add New Row', Icons.add_circle, Color(0xFFFF9800)),
                                ...provider.columns.map((col) => Padding(
                                  padding: const EdgeInsets.symmetric(vertical: 6.0),
                                  child: TextFormField(
                                    initialValue: _newRow![col]?.toString() ?? '',
                                    decoration: InputDecoration(
                                      labelText: col,
                                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                                      filled: true,
                                      fillColor: Colors.grey.shade50,
                                    ),
                                    onSaved: (v) => _newRow![col] = v,
                                    validator: (v) => v == null || v.isEmpty ? 'Required' : null,
                                  ),
                                )),
                                SizedBox(height: 16),
                                Row(
                                  children: [
                                    _buildActionButton(
                                      text: 'Save',
                                      icon: Icons.save,
                                      color: Color(0xFF4CAF50),
                                      onPressed: () async {
                                        if (_formKey.currentState!.validate()) {
                                          _formKey.currentState!.save();
                                          await provider.addRow(_newRow!);
                                          setState(() { _showAddRow = false; _newRow = null; });
                                          WidgetsBinding.instance.addPostFrameCallback((_) {
                                            ScaffoldMessenger.of(context).showSnackBar(
                                              SnackBar(
                                                content: Text('Row added successfully!'),
                                                backgroundColor: Colors.green,
                                                behavior: SnackBarBehavior.floating,
                                              ),
                                            );
                                          });
                                        }
                                      },
                                    ),
                                    SizedBox(width: 8),
                                    _buildActionButton(
                                      text: 'Cancel',
                                      icon: Icons.cancel,
                                      color: Color(0xFFF44336),
                                      onPressed: () {
                                        setState(() { _showAddRow = false; _newRow = null; });
                                      },
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    
                    // Edit Row Form
                    if (_editRow != null)
                      Card(
                        elevation: 2,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                        margin: EdgeInsets.only(bottom: 16),
                        child: Padding(
                          padding: const EdgeInsets.all(16.0),
                          child: Form(
                            key: _formKey,
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                _buildSectionHeader('Edit Row ${_foundIndex! + 1}', Icons.edit, theme.colorScheme.secondary),
                                SizedBox(height: 16),
                                Text(
                                  'Row Data:',
                                  style: TextStyle(fontSize: 14, fontWeight: FontWeight.bold, color: Colors.grey.shade700),
                                ),
                                SizedBox(height: 8),
                                ..._editColumns.asMap().entries.map((entry) {
                                  int index = entry.key;
                                  String col = entry.value;
                                  return Padding(
                                    padding: const EdgeInsets.symmetric(vertical: 6.0),
                                    child: TextFormField(
                                      controller: _columnControllers.length > index ? _columnControllers[index] : null,
                                      decoration: InputDecoration(
                                        labelText: col,
                                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                                        filled: true,
                                        fillColor: Colors.grey.shade50,
                                      ),
                                      onSaved: (v) => _editRow![col] = v,
                                      validator: (v) => v == null || v.isEmpty ? 'Required' : null,
                                    ),
                                  );
                                }).toList(),
                                SizedBox(height: 16),
                                Row(
                                  children: [
                                    _buildActionButton(
                                      text: 'Save',
                                      icon: Icons.save,
                                      color: Color(0xFF4CAF50),
                                      onPressed: () => _save(context),
                                    ),
                                    SizedBox(width: 8),
                                    _buildActionButton(
                                      text: 'Delete',
                                      icon: Icons.delete,
                                      color: Color(0xFFF44336),
                                      onPressed: () async {
                                        if (_foundIndex != null) {
                                          final provider = Provider.of<DataProvider>(context, listen: false);
                                          await provider.deleteRow(_foundIndex!);
                                          setState(() { _foundIndex = null; _editRow = null; });
                                          WidgetsBinding.instance.addPostFrameCallback((_) {
                                            ScaffoldMessenger.of(context).showSnackBar(
                                              SnackBar(
                                                content: Text('Row deleted successfully!'),
                                                backgroundColor: Colors.red,
                                                behavior: SnackBarBehavior.floating,
                                              ),
                                            );
                                          });
                                        }
                                      },
                                    ),
                                    SizedBox(width: 8),
                                    _buildActionButton(
                                      text: 'Cancel',
                                      icon: Icons.cancel,
                                      color: Colors.grey,
                                      onPressed: () {
                                        setState(() { _foundIndex = null; _editRow = null; });
                                      },
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    
                    // Show All Data Table
                    if (_showAll)
                      Card(
                        elevation: 2,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                        margin: EdgeInsets.only(bottom: 16),
                        child: Padding(
                          padding: const EdgeInsets.all(16.0),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              _buildSectionHeader('All Data (${provider.rows.length} rows)', Icons.table_chart, theme.colorScheme.primary),
                              SizedBox(height: 16),
                              SingleChildScrollView(
                                scrollDirection: Axis.horizontal,
                                child: Container(
                                  constraints: BoxConstraints(minWidth: MediaQuery.of(context).size.width - 64),
                                  child: DataTable(
                                headingRowColor: MaterialStateProperty.all(theme.colorScheme.primary.withOpacity(0.1)),
                                headingTextStyle: TextStyle(fontWeight: FontWeight.bold, color: theme.colorScheme.primary),
                                dataRowHeight: 40,
                                headingRowHeight: 44,
                                columns: [
                                  if (provider.isCurrentDatasetCopy)
                                    DataColumn(
                                      label: Container(
                                        padding: EdgeInsets.symmetric(horizontal: 8),
                                        child: Text('Status', style: TextStyle(fontSize: 12)),
                                      ),
                                      numeric: false,
                                    ),
                                  ...provider.columns.map((col) => DataColumn(
                                    label: Container(
                                      padding: EdgeInsets.symmetric(horizontal: 8),
                                      child: Text(
                                        col,
                                        style: TextStyle(fontSize: 12),
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ),
                                    numeric: false,
                                  )).toList(),
                                ],
                                rows: provider.rows.asMap().entries.map((entry) {
                                  int idx = entry.key;
                                  var row = entry.value;
                                  final rowStatus = provider.isCurrentDatasetCopy ? provider.getRowStatus(idx) : null;
                                  
                                  return DataRow(
                                    cells: [
                                      if (provider.isCurrentDatasetCopy)
                                        DataCell(
                                          Container(
                                            padding: EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                            decoration: BoxDecoration(
                                              color: rowStatus == 'New' ? Colors.green : 
                                                     rowStatus == 'Updated' ? Colors.orange : Colors.grey.shade400,
                                              borderRadius: BorderRadius.circular(4),
                                            ),
                                            child: Text(
                                              rowStatus ?? 'Original',
                                              style: TextStyle(
                                                color: Colors.white,
                                                fontSize: 10,
                                                fontWeight: FontWeight.bold,
                                              ),
                                            ),
                                          ),
                                        ),
                                      ...provider.columns.map((col) => DataCell(
                                        Container(
                                          padding: EdgeInsets.symmetric(horizontal: 8),
                                          child: Text(
                                            row[col]?.toString() ?? '',
                                            style: TextStyle(fontSize: 11),
                                            overflow: TextOverflow.ellipsis,
                                            maxLines: 1,
                                          ),
                                        ),
                                      )).toList(),
                                    ],
                                    onSelectChanged: (_) => _onRowTap(idx, row, provider.columns),
                                  );
                                }).toList(),
                              ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    
                    // Search Results List
                    if (_searchResults.isNotEmpty && _editRow == null && !_showAddRow)
                      Card(
                        elevation: 2,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                        margin: EdgeInsets.only(bottom: 16),
                        child: Padding(
                          padding: const EdgeInsets.all(16.0),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              _buildSectionHeader('Search Results (${_searchResults.length} found)', Icons.list, theme.colorScheme.primary),
                              SizedBox(height: 12),
                              ..._searchResults.map((idx) {
                                final row = provider.rows[idx];
                                return Card(
                                  margin: EdgeInsets.symmetric(vertical: 4),
                                  elevation: 1,
                                  child: ListTile(
                                    leading: Container(
                                      width: 30,
                                      height: 30,
                                      decoration: BoxDecoration(
                                        color: theme.colorScheme.primary.withOpacity(0.1),
                                        borderRadius: BorderRadius.circular(8),
                                      ),
                                      child: Center(
                                        child: Text(
                                          '${idx + 1}',
                                          style: TextStyle(
                                            fontWeight: FontWeight.bold,
                                            color: theme.colorScheme.primary,
                                          ),
                                        ),
                                      ),
                                    ),
                                    title: Text(
                                      'Row ${idx + 1}',
                                      style: TextStyle(fontWeight: FontWeight.w600),
                                    ),
                                    subtitle: Text(
                                      provider.columns.take(2).map((col) => '${row[col]}').join(', '),
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                    trailing: Icon(Icons.chevron_right, color: theme.colorScheme.primary),
                                    onTap: () => _onRowTap(idx, row, provider.columns),
                                  ),
                                );
                              }).toList(),
                            ],
                          ),
                        ),
                      ),
                    
                    // No Selection Message
                    if (!_showAddRow && _editRow == null && _searchResults.isEmpty && !_showAll)
                      Container(
                        padding: EdgeInsets.symmetric(vertical: 60),
                        child: Column(
                          children: [
                            Icon(Icons.search_off, size: 64, color: Colors.grey.shade400),
                            SizedBox(height: 16),
                            Text(
                              'No row selected',
                              style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: Colors.grey.shade600),
                            ),
                            SizedBox(height: 8),
                            Text(
                              'Search for a row, click "Add Row" to add a new one,\nor "Show All" to view all data',
                              style: TextStyle(color: Colors.grey.shade500),
                              textAlign: TextAlign.center,
                            ),
                          ],
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}