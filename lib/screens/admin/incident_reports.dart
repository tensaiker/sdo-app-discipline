import 'dart:async'; // ✅ Added for the Auto-Sync Timer
import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:intl/intl.dart';
import 'package:discipline/services/api_service.dart';

class AdminIncidentReports extends StatefulWidget {
  const AdminIncidentReports({super.key});

  @override
  State<AdminIncidentReports> createState() => _AdminIncidentReportsState();
}

class _AdminIncidentReportsState extends State<AdminIncidentReports> {
  String _searchQuery = "";
  String _selectedTab = "All";

  // ✅ NEW: MySQL State Variables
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
    // ✅ NEW: Auto-syncs with MySQL every 5 seconds!
    _syncTimer =
        Timer.periodic(const Duration(seconds: 5), (_) => _fetchMySQLData());
  }

  @override
  void dispose() {
    _syncTimer?.cancel();
    super.dispose();
  }

  // ✅ NEW: Fetch from MySQL Database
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
      print("Error fetching MySQL incidents: $e");
      if (mounted) setState(() => _isLoading = false);
    }
  }

  // ✅ FIX: Now only updates MySQL directly (Master Database)
  Future<void> _updateStatus(
      String newStatus, Map<String, dynamic> incidentData) async {
    try {
      // ✅ FIX: Use the exact keys from your MySQL database
      bool success = await ApiService().updateIncidentStatusToWeb(
        reporterId: incidentData['reported_by_id']?.toString() ?? '',
        desc: incidentData['description']?.toString() ?? '',
        newStatus: newStatus,
      );

      if (success) {
        _fetchMySQLData(); // Refresh list immediately!
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text("Incident marked as ${newStatus.toUpperCase()}"),
            backgroundColor: Colors.green,
          ),
        );
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text("Failed to update status."),
            backgroundColor: Colors.red,
          ),
        );
      }
    } catch (e) {
      print("Error: $e");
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
                    color: isSelected ? Colors.white : Colors.black,
                  ),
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
              : _buildMySQLDataList(), // ✅ Replaced Firebase StreamBuilder!
        ),
      ],
    );
  }

  // ✅ NEW: Uses local list from MySQL API
  Widget _buildMySQLDataList() {
    var filteredDocs = _incidentsData.where((data) {
      // MySQL uses 'reported_by_id' instead of 'reporterID'
      String sID = (data['reported_by_id'] ?? "").toString().toLowerCase();
      bool matchesSearch = sID.contains(_searchQuery);

      String status = (data['status'] ?? 'pending').toString().toLowerCase();
      bool matchesTab =
          _selectedTab == "All" || status == _selectedTab.toLowerCase();

      return matchesSearch && matchesTab;
    }).toList();

    if (filteredDocs.isEmpty) {
      return const Center(child: Text("No incident reports found."));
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

  // ✅ UPDATED: Takes a Map instead of DocumentSnapshot, and maps MySQL keys
  Widget _buildIncidentCard(Map<String, dynamic> data) {
    String status = (data['status'] ?? 'pending').toString().toLowerCase();
    String evidenceUrl =
        data['evidence_url'] ?? ""; // MySQL uses 'evidence_url'

    return Container(
      margin: const EdgeInsets.only(bottom: 20),
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(color: Colors.black.withOpacity(0.05), blurRadius: 10),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                (data['type'] ?? "VIOLATION").toString().toUpperCase(),
                style: const TextStyle(
                  fontWeight: FontWeight.w900,
                  fontSize: 16,
                ),
              ),
              _statusBadge(status),
            ],
          ),
          const Divider(height: 30),
          // MySQL keys mapped here
          _infoRow("REPORTER ID:", data['reported_by_id'] ?? "N/A"),
          _infoRow("REPORTER NAME:", data['reported_name'] ?? "Unknown"),

          const SizedBox(height: 15),

          // --- EVIDENCE VIEWING SECTION ---
          const Text(
            "EVIDENCE:",
            style: TextStyle(
              color: Colors.grey,
              fontWeight: FontWeight.bold,
              fontSize: 11,
            ),
          ),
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
            const Text(
              "No photo evidence provided.",
              style: TextStyle(fontSize: 12, fontStyle: FontStyle.italic),
            ),

          const SizedBox(height: 15),
          const Text(
            "DESCRIPTION:",
            style: TextStyle(
              color: Colors.grey,
              fontWeight: FontWeight.bold,
              fontSize: 11,
            ),
          ),
          Container(
            width: double.infinity,
            margin: const EdgeInsets.only(top: 8, bottom: 20),
            padding: const EdgeInsets.all(15),
            decoration: BoxDecoration(
              color: _cardColor,
              borderRadius: BorderRadius.circular(15),
            ),
            child: Text(data['description'] ?? "No details provided."),
          ),

          // --- ACTION BUTTONS ---
          if (status == 'pending')
            Row(
              children: [
                Expanded(
                  child: _actionButton(
                    "APPROVE",
                    Colors.green,
                    () => _updateStatus('approved', data),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _actionButton(
                    "DECLINE",
                    Colors.red,
                    () => _updateStatus('declined', data),
                  ),
                ),
              ],
            )
          else if (status == 'approved')
            _actionButton(
              "MARK AS RESOLVED",
              _darkBrown,
              () => _updateStatus('resolved', data),
            )
          else
            const Center(
              child: Text(
                "✅ ACTION COMPLETED",
                style: TextStyle(
                  color: Colors.green,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _infoRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(
        children: [
          Text(
            "$label ",
            style: const TextStyle(
              color: Colors.grey,
              fontWeight: FontWeight.bold,
              fontSize: 10,
            ),
          ),
          Text(
            value,
            style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12),
          ),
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
        borderRadius: BorderRadius.circular(5),
      ),
      child: Text(
        status.toUpperCase(),
        style: TextStyle(
          color: color,
          fontWeight: FontWeight.bold,
          fontSize: 10,
        ),
      ),
    );
  }

  Widget _actionButton(String label, Color color, VoidCallback onPressed) {
    return SizedBox(
      height: 45,
      child: ElevatedButton(
        onPressed: onPressed,
        style: ElevatedButton.styleFrom(
          backgroundColor: color,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(10),
          ),
        ),
        child: Text(
          label,
          style: const TextStyle(
            color: Colors.white,
            fontWeight: FontWeight.bold,
            fontSize: 12,
          ),
        ),
      ),
    );
  }
}
