import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:http/http.dart' as http;
import '../../services/api_service.dart'; // Ensure this path is correct

class AdminIncidentReports extends StatefulWidget {
  const AdminIncidentReports({super.key});

  @override
  State<AdminIncidentReports> createState() => _AdminIncidentReportsState();
}

class _AdminIncidentReportsState extends State<AdminIncidentReports> {
  String _searchQuery = "";
  String _selectedTab = "All";

  List<dynamic> _incidentsData = [];
  bool _isLoading = true;
  Timer? _syncTimer;

  final Color _darkBrown = const Color(0xFF513C2C);
  final Color _bgColor = const Color(0xFFE5DCD3);
  final Color _cardColor = const Color(0xFFF9F7F2);

  @override
  void initState() {
    super.initState();
    _fetchMySQLData();
    // Auto-sync every 5 seconds to keep the Admin view updated live
    _syncTimer =
        Timer.periodic(const Duration(seconds: 5), (_) => _fetchMySQLData());
  }

  @override
  void dispose() {
    _syncTimer?.cancel();
    super.dispose();
  }

  // ✅ FETCH FROM MYSQL
  Future<void> _fetchMySQLData() async {
    try {
      final data = await ApiService().fetchIncidents();
      if (mounted) {
        setState(() {
          _incidentsData = data;
          _isLoading = false;
        });
      }
    } catch (e) {
      debugPrint("Error fetching MySQL incidents: $e");
      if (mounted) setState(() => _isLoading = false);
    }
  }

  // ✅ UPDATE STATUS (Approved/Resolved/Declined)
  Future<void> _updateStatus(
      String newStatus, Map<String, dynamic> incidentData) async {
    try {
      // Mapping to the specific keys used in your database/backend
      bool success = await ApiService().updateIncidentStatusToWeb(
        reporterId: incidentData['user_id']?.toString() ?? '',
        desc: incidentData['violation_details']?.toString() ?? '',
        newStatus: newStatus,
      );

      if (success) {
        _fetchMySQLData(); // Refresh immediately
        if (!mounted) return;
        _showSnackBar("Incident marked as ${newStatus.toUpperCase()}",
            isError: false);
      } else {
        _showSnackBar("Failed to update status on MySQL server.",
            isError: true);
      }
    } catch (e) {
      debugPrint("Update Status Error: $e");
    }
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        // 1. SEARCH BAR
        Padding(
          padding: const EdgeInsets.all(20.0),
          child: TextField(
            onChanged: (val) =>
                setState(() => _searchQuery = val.toLowerCase()),
            decoration: InputDecoration(
              hintText: "Search Student ID...",
              prefixIcon: Icon(Icons.search, color: _darkBrown),
              filled: true,
              fillColor: _cardColor,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(30),
                borderSide: BorderSide.none,
              ),
            ),
          ),
        ),

        // 2. CATEGORY TABS
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: Row(
            children: ["All", "Pending", "Approved", "Resolved"].map((tab) {
              bool isSelected = _selectedTab == tab;
              return Padding(
                padding: const EdgeInsets.only(right: 10),
                child: ChoiceChip(
                  label: Text(tab),
                  selected: isSelected,
                  selectedColor: _darkBrown,
                  labelStyle: TextStyle(
                      color: isSelected ? Colors.white : Colors.black),
                  onSelected: (selected) {
                    if (selected) setState(() => _selectedTab = tab);
                  },
                ),
              );
            }).toList(),
          ),
        ),

        const SizedBox(height: 20),

        // 3. INCIDENT LIST
        Expanded(
          child: _isLoading
              ? const Center(child: CircularProgressIndicator())
              : _buildMySQLDataList(),
        ),
      ],
    );
  }

  Widget _buildMySQLDataList() {
    var filteredDocs = _incidentsData.where((data) {
      // Filtering based on MySQL Column: 'user_id'
      String sID = (data['user_id'] ?? "").toString().toLowerCase();
      bool matchesSearch = sID.contains(_searchQuery);

      String status = (data['status'] ?? 'pending').toString().toLowerCase();
      bool matchesTab =
          _selectedTab == "All" || status == _selectedTab.toLowerCase();

      return matchesSearch && matchesTab;
    }).toList();

    if (filteredDocs.isEmpty) {
      return const Center(child: Text("No incident reports found in MySQL."));
    }

    return RefreshIndicator(
      onRefresh: _fetchMySQLData,
      child: ListView.builder(
        padding: const EdgeInsets.symmetric(horizontal: 20),
        itemCount: filteredDocs.length,
        itemBuilder: (context, index) =>
            _buildIncidentCard(filteredDocs[index]),
      ),
    );
  }

  Widget _buildIncidentCard(Map<String, dynamic> data) {
    String status = (data['status'] ?? 'pending').toString().toLowerCase();
    String evidenceUrl = data['evidence_url'] ?? "";

    return Container(
      margin: const EdgeInsets.only(bottom: 20),
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(color: Colors.black.withOpacity(0.05), blurRadius: 10)
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                (data['violation_category'] ?? "VIOLATION")
                    .toString()
                    .toUpperCase(),
                style:
                    const TextStyle(fontWeight: FontWeight.w900, fontSize: 16),
              ),
              _statusBadge(status),
            ],
          ),
          const Divider(height: 30),

          _infoRow("REPORTER ID:", data['user_id'] ?? "N/A"),
          _infoRow("REPORTER NAME:", data['reporter_name'] ?? "Unknown"),

          const SizedBox(height: 15),

          const Text("EVIDENCE:",
              style: TextStyle(
                  color: Colors.grey,
                  fontWeight: FontWeight.bold,
                  fontSize: 11)),
          const SizedBox(height: 8),

          if (evidenceUrl.isNotEmpty)
            ClipRRect(
              borderRadius: BorderRadius.circular(12),
              child: Image.network(
                evidenceUrl,
                height: 150,
                width: double.infinity,
                fit: BoxFit.cover,
                errorBuilder: (context, error, stackTrace) => Container(
                  height: 100,
                  color: Colors.grey[200],
                  child: const Icon(Icons.broken_image),
                ),
              ),
            )
          else
            const Text("No photo evidence provided.",
                style: TextStyle(fontSize: 12, fontStyle: FontStyle.italic)),

          const SizedBox(height: 15),
          const Text("DESCRIPTION:",
              style: TextStyle(
                  color: Colors.grey,
                  fontWeight: FontWeight.bold,
                  fontSize: 11)),
          Container(
            width: double.infinity,
            margin: const EdgeInsets.only(top: 8, bottom: 20),
            padding: const EdgeInsets.all(15),
            decoration: BoxDecoration(
                color: _cardColor, borderRadius: BorderRadius.circular(15)),
            child: Text(data['violation_details'] ?? "No details provided."),
          ),

          // Action Buttons based on status
          if (status == 'pending')
            Row(
              children: [
                Expanded(
                    child: _actionButton("APPROVE", Colors.green,
                        () => _updateStatus('approved', data))),
                const SizedBox(width: 10),
                Expanded(
                    child: _actionButton("DECLINE", Colors.red,
                        () => _updateStatus('declined', data))),
              ],
            )
          else if (status == 'approved')
            _actionButton("MARK AS RESOLVED", _darkBrown,
                () => _updateStatus('resolved', data))
          else
            const Center(
                child: Text("✅ ACTION COMPLETED",
                    style: TextStyle(
                        color: Colors.green, fontWeight: FontWeight.bold))),
        ],
      ),
    );
  }

  // --- UI HELPER WIDGETS ---

  Widget _infoRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(
        children: [
          Text("$label ",
              style: const TextStyle(
                  color: Colors.grey,
                  fontWeight: FontWeight.bold,
                  fontSize: 10)),
          Text(value,
              style:
                  const TextStyle(fontWeight: FontWeight.bold, fontSize: 12)),
        ],
      ),
    );
  }

  Widget _statusBadge(String status) {
    Color color = status == 'pending'
        ? Colors.amber
        : (status == 'approved' ? Colors.blue : Colors.green);
    if (status == 'declined') color = Colors.red;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
          color: color.withOpacity(0.1),
          borderRadius: BorderRadius.circular(5)),
      child: Text(status.toUpperCase(),
          style: TextStyle(
              color: color, fontWeight: FontWeight.bold, fontSize: 10)),
    );
  }

  Widget _actionButton(String label, Color color, VoidCallback onPressed) {
    return SizedBox(
      height: 45,
      width: double.infinity,
      child: ElevatedButton(
        onPressed: onPressed,
        style: ElevatedButton.styleFrom(
            backgroundColor: color,
            shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(10))),
        child: Text(label,
            style: const TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.bold,
                fontSize: 12)),
      ),
    );
  }

  void _showSnackBar(String msg, {required bool isError}) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(msg),
        backgroundColor: isError ? Colors.red : Colors.green));
  }
}
