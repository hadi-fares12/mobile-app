import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'data_provider.dart';
import 'package:excel/excel.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import 'dart:io' as io;
import 'package:path/path.dart' as path;

class CreateInvoicePage extends StatefulWidget {
  @override
  State<CreateInvoicePage> createState() => _CreateInvoicePageState();
}

class _CreateInvoicePageState extends State<CreateInvoicePage> {
  final _searchController = TextEditingController();
  final _invoiceNameController = TextEditingController();
  List<Map<String, dynamic>> _foundRows = [];
  Map<String, dynamic>? _selectedItem;
  final _quantityController = TextEditingController(text: '1');
  List<Map<String, dynamic>> _invoiceItems = [];
  String? _selectedDataset;
  bool _invoiceCreated = false;

  @override
  void initState() {
    super.initState();
    _invoiceNameController.text = 'Invoice_${DateTime.now().millisecondsSinceEpoch}';
  }

  void _search(BuildContext context) {
    final provider = Provider.of<DataProvider>(context, listen: false);
    final query = _searchController.text.trim();
    if (query.isEmpty) return;
    final results = provider.search(query);
    setState(() { 
      _foundRows = results;
      _selectedItem = null;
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

  void _selectItem(Map<String, dynamic> item) {
    setState(() {
      _selectedItem = item;
      _quantityController.text = '1';
    });
  }

  void _addToInvoice() {
    if (_selectedItem == null) return;
    
    final quantity = int.tryParse(_quantityController.text) ?? 1;
    if (quantity <= 0) return;

    // Create a simplified item with only needed fields
    final simplifiedItem = {
      'Item Code': _selectedItem!['Item Code'] ?? _selectedItem!['item_code'] ?? _selectedItem!['ITEM_CODE'] ?? _selectedItem!['Item code'] ?? '',
      'Item Name': _selectedItem!['Item Name'] ?? _selectedItem!['item_name'] ?? _selectedItem!['ITEM_NAME'] ?? _selectedItem!['Item_name'] ?? '',
      'Quantity': quantity, // Only selected quantity
    };

    setState(() {
      _invoiceItems.add(simplifiedItem);
      _selectedItem = null;
      _quantityController.text = '1';
    });
  }

  void _removeInvoiceItem(int index) {
    setState(() {
      _invoiceItems.removeAt(index);
    });
  }

  void _createInvoice() {
    if (_invoiceNameController.text.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Please enter invoice name'), backgroundColor: Colors.red),
      );
      return;
    }

    setState(() {
      _invoiceCreated = true;
    });
    
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('Invoice created! You can now add items.'), backgroundColor: Colors.green),
    );
  }

  Future<void> _exportInvoice() async {
    if (_invoiceItems.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('No items in invoice'), backgroundColor: Colors.red),
      );
      return;
    }

    try {
      var excel = Excel.createExcel();
      
      // Create only one sheet - the invoice sheet
      String sheetName = 'Invoice';
      Sheet sheet = excel[sheetName];
      
      // Define specific headers we want
      List<String> headers = ['Item Code', 'Item Name', 'Quantity'];
      
      // Write header
      sheet.appendRow(headers);
      
      // Write invoice items with only the specific fields
      for (var item in _invoiceItems) {
        List<String> row = [
          item['Item Code']?.toString() ?? '',
          item['Item Name']?.toString() ?? '',
          item['Quantity']?.toString() ?? '1', // This is the SELECTED quantity only
        ];
        sheet.appendRow(row);
      }
      
      // Save to temporary file
      final tempDir = await getTemporaryDirectory();
      String fileName = '${_invoiceNameController.text.trim()}.xlsx';
      final tempFile = io.File(path.join(tempDir.path, fileName));
      await tempFile.writeAsBytes(excel.encode()!);
      
      // Share via WhatsApp and other apps
      await Share.shareXFiles(
        [XFile(tempFile.path)],
        text: 'Invoice: ${_invoiceNameController.text.trim()}',
        subject: 'Invoice',
      );
      
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Invoice shared successfully!'), backgroundColor: Colors.green),
      );
      
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Error sharing invoice: $e'), backgroundColor: Colors.red),
      );
    }
  }

  void _clearInvoice() {
    setState(() {
      _invoiceItems.clear();
      _invoiceCreated = false;
      _invoiceNameController.text = 'Invoice_${DateTime.now().millisecondsSinceEpoch}';
    });
  }

  @override
  Widget build(BuildContext context) {
    final provider = Provider.of<DataProvider>(context);
    
    if (provider.datasetNames.isEmpty) {
      return Scaffold(
        appBar: AppBar(title: Text('Create Invoice')),
        body: Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(Icons.folder_open, size: 64, color: Colors.grey.shade400),
              SizedBox(height: 16),
              Text('No Excel datasets available', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
              SizedBox(height: 8),
              Text('Please import an Excel file first'),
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
        title: Text('Create Invoice'),
        backgroundColor: Color(0xFF9C27B0),
        elevation: 0,
      ),
      body: Container(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              Color(0xFF9C27B0).withOpacity(0.1),
              Colors.white,
            ],
          ),
        ),
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(16.0),
          child: Column(
            children: [
              // Invoice Creation Section
              Card(
                elevation: 4,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                child: Padding(
                  padding: const EdgeInsets.all(16.0),
                  child: Column(
                    children: [
                      Row(
                        children: [
                          Icon(Icons.receipt, color: Color(0xFF9C27B0)),
                          SizedBox(width: 8),
                          Text('Invoice Details', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                        ],
                      ),
                      SizedBox(height: 16),
                      TextField(
                        controller: _invoiceNameController,
                        decoration: InputDecoration(
                          labelText: 'Invoice Name',
                          border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                          prefixIcon: Icon(Icons.label),
                        ),
                        enabled: !_invoiceCreated,
                      ),
                      SizedBox(height: 16),
                      if (!_invoiceCreated)
                        SizedBox(
                          width: double.infinity,
                          child: ElevatedButton.icon(
                            icon: Icon(Icons.create),
                            label: Text('Create Invoice'),
                            onPressed: _createInvoice,
                            style: ElevatedButton.styleFrom(
                              backgroundColor: Color(0xFF9C27B0),
                              foregroundColor: Colors.white,
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
              SizedBox(height: 16),

              if (_invoiceCreated) ...[
                // Dataset Selection
                Card(
                  elevation: 4,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                  child: Padding(
                    padding: const EdgeInsets.all(16.0),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Icon(Icons.folder, color: Colors.blue),
                            SizedBox(width: 8),
                            Text('Select Dataset', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                          ],
                        ),
                        SizedBox(height: 12),
                        DropdownButtonFormField<String>(
                          value: provider.selectedName,
                          decoration: InputDecoration(
                            border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                          ),
                          items: provider.datasetNames.map((name) {
                            return DropdownMenuItem(value: name, child: Text(name));
                          }).toList(),
                          onChanged: (value) {
                            if (value != null) {
                              provider.selectDataset(value);
                              setState(() {
                                _foundRows.clear();
                                _selectedItem = null;
                              });
                            }
                          },
                        ),
                      ],
                    ),
                  ),
                ),
                SizedBox(height: 16),

                // Search Section
                Card(
                  elevation: 4,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                  child: Padding(
                    padding: const EdgeInsets.all(16.0),
                    child: Column(
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: TextField(
                                controller: _searchController,
                                decoration: InputDecoration(
                                  labelText: 'Search item',
                                  hintText: 'Enter search term or scan barcode...',
                                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                                  prefixIcon: Icon(Icons.search),
                                ),
                              ),
                            ),
                            SizedBox(width: 8),
                            Container(
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(12),
                                gradient: LinearGradient(colors: [Colors.blue, Colors.blue.withOpacity(0.8)]),
                              ),
                              child: ElevatedButton(
                                onPressed: () => _search(context),
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: Colors.transparent,
                                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                                ),
                                child: Icon(Icons.search, color: Colors.white),
                              ),
                            ),
                            SizedBox(width: 8),
                            Container(
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(12),
                                gradient: LinearGradient(colors: [Colors.green, Colors.green.withOpacity(0.8)]),
                              ),
                              child: ElevatedButton(
                                onPressed: () => _scanBarcode(context),
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: Colors.transparent,
                                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                                ),
                                child: Icon(Icons.qr_code_scanner, color: Colors.white),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
                SizedBox(height: 16),

                // Search Results
                if (_foundRows.isNotEmpty)
                  Card(
                    elevation: 4,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                    child: Padding(
                      padding: const EdgeInsets.all(16.0),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('Search Results (${_foundRows.length} found)', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                          SizedBox(height: 12),
                          Container(
                            height: 200,
                            child: ListView.builder(
                              itemCount: _foundRows.length,
                              itemBuilder: (context, index) {
                                final item = _foundRows[index];
                                
                                return ListTile(
                                  title: Text('${item['Item Code'] ?? item['item_code'] ?? item['Item code'] ?? ''} - ${item['Item Name'] ?? item['item_name'] ?? item['Item_name'] ?? ''}'),
                                  subtitle: Text('Barcode: ${item['Barcode'] ?? item['barcode'] ?? ''}'),
                                  onTap: () => _selectItem(item),
                                  trailing: _selectedItem == item ? Icon(Icons.check_circle, color: Colors.green) : null,
                                );
                              },
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),

                // Selected Item and Quantity
                if (_selectedItem != null)
                  Card(
                    elevation: 4,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                    child: Padding(
                      padding: const EdgeInsets.all(16.0),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('Selected Item', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                          SizedBox(height: 12),
                          Text('${_selectedItem!['Item Code'] ?? _selectedItem!['item_code'] ?? _selectedItem!['Item code'] ?? ''} - ${_selectedItem!['Item Name'] ?? _selectedItem!['item_name'] ?? _selectedItem!['Item_name'] ?? ''}'),
                          SizedBox(height: 16),
                          Row(
                            children: [
                              Expanded(
                                child: TextField(
                                  controller: _quantityController,
                                  decoration: InputDecoration(
                                    labelText: 'Quantity',
                                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                                  ),
                                  keyboardType: TextInputType.number,
                                ),
                              ),
                              SizedBox(width: 16),
                              Expanded(
                                child: ElevatedButton.icon(
                                  icon: Icon(Icons.add),
                                  label: Text('Add to Invoice'),
                                  onPressed: _addToInvoice,
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: Colors.green,
                                    foregroundColor: Colors.white,
                                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),

                // Invoice Items
                if (_invoiceItems.isNotEmpty)
                  Card(
                    elevation: 4,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                    child: Padding(
                      padding: const EdgeInsets.all(16.0),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Text('Invoice Items (${_invoiceItems.length})', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                            ],
                          ),
                          SizedBox(height: 12),
                          Container(
                            height: 200,
                            child: ListView.builder(
                              itemCount: _invoiceItems.length,
                              itemBuilder: (context, index) {
                                final item = _invoiceItems[index];
                                return Card(
                                  margin: EdgeInsets.symmetric(vertical: 4),
                                  child: ListTile(
                                    title: Text('${item['Item Code']} - ${item['Item Name']}'),
                                    subtitle: Text('Qty: ${item['Quantity']}'),
                                    trailing: IconButton(
                                      icon: Icon(Icons.remove_circle, color: Colors.red),
                                      onPressed: () => _removeInvoiceItem(index),
                                    ),
                                  ),
                                );
                              },
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),

                // Action Buttons
                if (_invoiceCreated)
                  Card(
                    elevation: 4,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                    child: Padding(
                      padding: const EdgeInsets.all(16.0),
                      child: Row(
                        children: [
                          Expanded(
                            child: ElevatedButton.icon(
                              icon: Icon(Icons.share),
                              label: Text('Share via WhatsApp'),
                              onPressed: _invoiceItems.isNotEmpty ? _exportInvoice : null,
                              style: ElevatedButton.styleFrom(
                                backgroundColor: Color(0xFF25D366),
                                foregroundColor: Colors.white,
                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                              ),
                            ),
                          ),
                          SizedBox(width: 16),
                          Expanded(
                            child: ElevatedButton.icon(
                              icon: Icon(Icons.clear),
                              label: Text('Clear Invoice'),
                              onPressed: _clearInvoice,
                              style: ElevatedButton.styleFrom(
                                backgroundColor: Colors.red,
                                foregroundColor: Colors.white,
                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
              ],
              SizedBox(height: 20),
            ],
          ),
        ),
      ),
    );
  }
}