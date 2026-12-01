
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

class AntreanMlfqPage extends StatelessWidget {
  const AntreanMlfqPage({super.key});

  Color priorityColor(String priority) {
    switch (priority) {
      case 'Q0':
        return Colors.red;
      case 'Q1':
        return Colors.orange;
      default:
        return Colors.blue;
    }
  }

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 3,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Antrean MLFQ'),
          backgroundColor: const Color(0xFF1565C0),
          foregroundColor: Colors.white,
          bottom: const TabBar(
            labelColor: Colors.white,
            unselectedLabelColor: Colors.white70,
            tabs: [
              Tab(text: 'Q0 Kritis'),
              Tab(text: 'Q1 Mendesak'),
              Tab(text: 'Q2 Normal'),
            ],
          ),
        ),
        body: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
          stream: FirebaseFirestore.instance
              .collection('reports')
              .snapshots(),
          builder: (context, snapshot) {
            if (snapshot.hasError) {
              return const Center(
                child: Text('Gagal mengambil data antrean.'),
              );
            }

            if (snapshot.connectionState == ConnectionState.waiting) {
              return const Center(
                child: CircularProgressIndicator(),
              );
            }

            final reports = snapshot.data?.docs ?? [];

            // Hanya laporan yang belum selesai masuk antrean aktif.
            final activeReports = reports.where((report) {
              final status = report.data()['status'] ?? 'Menunggu';
              return status != 'Selesai';
            }).toList();

            activeReports.sort((a, b) {
              final aTime = a.data()['createdAt'] as Timestamp?;
              final bTime = b.data()['createdAt'] as Timestamp?;

              return (aTime?.millisecondsSinceEpoch ?? 0)
                  .compareTo(bTime?.millisecondsSinceEpoch ?? 0);
            });

            return TabBarView(
              children: ['Q0', 'Q1', 'Q2'].map((queue) {
                final queueReports = activeReports.where((report) {
                  final priority =
                      report.data()['priority'] ?? 'Q2';
                  return priority == queue;
                }).toList();

                if (queueReports.isEmpty) {
                  return Center(
                    child: Text('Belum ada laporan pada antrean $queue.'),
                  );
                }

                return ListView.builder(
                  padding: const EdgeInsets.all(16),
                  itemCount: queueReports.length,
                  itemBuilder: (context, index) {
                    final report = queueReports[index];
                    final data = report.data();

                    final status =
                        data['status'] ?? 'Menunggu';

                    return Card(
                      margin: const EdgeInsets.only(bottom: 12),
                      child: ListTile(
                        leading: CircleAvatar(
                          backgroundColor:
                              priorityColor(queue).withValues(alpha: 0.12),
                          child: Text(
                            queue,
                            style: TextStyle(
                              color: priorityColor(queue),
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                        title: Text(
                          data['locationText'] ?? '-',
                          style: const TextStyle(
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        subtitle: Padding(
                          padding: const EdgeInsets.only(top: 6),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Pelapor: ${data['reporterName'] ?? '-'}',
                              ),
                              Text('Status: $status'),
                              Text('Detail: ${data['details'] ?? '-'}'),
                            ],
                          ),
                        ),
                      ),
                    );
                  },
                );
              }).toList(),
            );
          },
        ),
      ),
    );
  }
}
