import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

const Color primaryRed = Color(0xFF1746A2);
const Color darkRed = Color(0xFF102B63);
const Color backgroundColor = Color(0xFFF3F6FC);
const Color textDark = Color(0xFF17243A);
const Color textMuted = Color(0xFF718096);

// ======================================================
// ADMIN PAGE - RESPONSIVE ENTERPRISE LAYOUT
// ======================================================

class AdminPage extends StatefulWidget {
  const AdminPage({super.key});

  @override
  State<AdminPage> createState() => _AdminPageState();
}

class _AdminPageState extends State<AdminPage> {
  int _selectedIndex = 0;

  final List<String> _titles = const [
    'Dashboard',
    'Manajemen Pengguna',
    'Data Ambulans',
    'Rumah Sakit',
  ];

  final List<IconData> _icons = const [
    Icons.dashboard_rounded,
    Icons.people_alt_rounded,
    Icons.airport_shuttle_rounded,
    Icons.local_hospital_rounded,
  ];

  Future<void> _logout() async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        title: const Text('Keluar dari akun?'),
        content: const Text('Apakah kamu yakin ingin keluar dari akun administrator?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Batal'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: primaryRed,
              foregroundColor: Colors.white,
            ),
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Keluar'),
          ),
        ],
      ),
    );

    if (confirm == true) {
      await FirebaseAuth.instance.signOut();
    }
  }

  @override
  Widget build(BuildContext context) {
    final pages = const [
      _DashboardTab(),
      _UsersTab(),
      _AmbulancesTab(),
      _HospitalsTab(),
    ];

    final email = FirebaseAuth.instance.currentUser?.email ?? 'Administrator';

    return LayoutBuilder(
      builder: (context, constraints) {
        final isDesktop = constraints.maxWidth >= 1000;

        return Scaffold(
          backgroundColor: backgroundColor,
          appBar: AppBar(
            elevation: 0,
            toolbarHeight: 70,
            backgroundColor: darkRed,
            foregroundColor: Colors.white,
            titleSpacing: isDesktop ? 24 : 16,
            title: Row(
              children: [
                Container(
                  width: 42,
                  height: 42,
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.13),
                    borderRadius: BorderRadius.circular(13),
                    border: Border.all(color: Colors.white.withValues(alpha: 0.18)),
                  ),
                  child: const Icon(Icons.health_and_safety_rounded, size: 25),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Text(
                        'Pusat Administrasi',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800, letterSpacing: -0.2),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        'AMBULANCE MLFQ + SSTF  •  ${_titles[_selectedIndex]}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontSize: 10, letterSpacing: 0.8, fontWeight: FontWeight.w600, color: Colors.white.withValues(alpha: 0.72)),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            actions: [
              if (isDesktop || constraints.maxWidth > 520)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 16),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(30),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(Icons.account_circle_outlined, size: 17),
                        const SizedBox(width: 7),
                        ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 190),
                          child: Text(email, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600)),
                        ),
                      ],
                    ),
                  ),
                ),
              IconButton(tooltip: 'Keluar', onPressed: _logout, icon: const Icon(Icons.logout_rounded)),
              const SizedBox(width: 10),
            ],
          ),
          body: isDesktop
              ? Row(
                  children: [
                    SizedBox(
                      width: 248,
                      child: _AdminSidebar(
                        selectedIndex: _selectedIndex,
                        titles: _titles,
                        icons: _icons,
                        onSelected: (index) => setState(() => _selectedIndex = index),
                      ),
                    ),
                    Expanded(
                      child: Container(
                        decoration: const BoxDecoration(
                          border: Border(left: BorderSide(color: Color(0xFFE3E9F2))),
                        ),
                        child: IndexedStack(index: _selectedIndex, children: pages),
                      ),
                    ),
                  ],
                )
              : IndexedStack(index: _selectedIndex, children: pages),
          bottomNavigationBar: isDesktop
              ? null
              : NavigationBar(
                  backgroundColor: Colors.white,
                  elevation: 8,
                  height: 68,
                  labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
                  selectedIndex: _selectedIndex,
                  indicatorColor: primaryRed.withValues(alpha: 0.11),
                  onDestinationSelected: (index) => setState(() => _selectedIndex = index),
                  destinations: const [
                    NavigationDestination(icon: Icon(Icons.dashboard_outlined), selectedIcon: Icon(Icons.dashboard_rounded, color: primaryRed), label: 'Dashboard'),
                    NavigationDestination(icon: Icon(Icons.people_outline), selectedIcon: Icon(Icons.people_rounded, color: primaryRed), label: 'Pengguna'),
                    NavigationDestination(icon: Icon(Icons.airport_shuttle_outlined), selectedIcon: Icon(Icons.airport_shuttle, color: primaryRed), label: 'Ambulans'),
                    NavigationDestination(icon: Icon(Icons.local_hospital_outlined), selectedIcon: Icon(Icons.local_hospital, color: primaryRed), label: 'Rumah Sakit'),
                  ],
                ),
        );
      },
    );
  }
}

class _AdminSidebar extends StatelessWidget {
  final int selectedIndex;
  final List<String> titles;
  final List<IconData> icons;
  final ValueChanged<int> onSelected;

  const _AdminSidebar({
    required this.selectedIndex,
    required this.titles,
    required this.icons,
    required this.onSelected,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      color: Colors.white,
      padding: const EdgeInsets.fromLTRB(14, 22, 14, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Padding(
            padding: EdgeInsets.fromLTRB(12, 2, 12, 14),
            child: Text('MENU UTAMA', style: TextStyle(fontSize: 10, fontWeight: FontWeight.w800, letterSpacing: 1.2, color: textMuted)),
          ),
          ...List.generate(titles.length, (index) {
            final selected = selectedIndex == index;
            return Padding(
              padding: const EdgeInsets.only(bottom: 7),
              child: Material(
                color: selected ? primaryRed.withValues(alpha: 0.09) : Colors.transparent,
                borderRadius: BorderRadius.circular(12),
                child: InkWell(
                  borderRadius: BorderRadius.circular(12),
                  onTap: () => onSelected(index),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 13),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(12),
                      border: selected ? Border.all(color: primaryRed.withValues(alpha: 0.12)) : null,
                    ),
                    child: Row(
                      children: [
                        Icon(icons[index], size: 19, color: selected ? primaryRed : textMuted),
                        const SizedBox(width: 12),
                        Expanded(child: Text(titles[index], style: TextStyle(fontSize: 12, fontWeight: selected ? FontWeight.w800 : FontWeight.w600, color: selected ? primaryRed : textDark))),
                        if (selected) Container(width: 5, height: 5, decoration: const BoxDecoration(color: primaryRed, shape: BoxShape.circle)),
                      ],
                    ),
                  ),
                ),
              ),
            );
          }),
          const Spacer(),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(color: backgroundColor, borderRadius: BorderRadius.circular(14)),
            child: const Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(Icons.health_and_safety_rounded, color: primaryRed, size: 23),
                SizedBox(height: 9),
                Text('Ambulance MLFQ + SSTF', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: textDark)),
                SizedBox(height: 4),
                Text('Panel administrasi sistem layanan ambulans.', style: TextStyle(fontSize: 10, height: 1.4, color: textMuted)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}


// ======================================================
// WIDGET BANTUAN
// ======================================================

class _SectionTitle extends StatelessWidget {
  final String title;
  final String subtitle;

  const _SectionTitle({
    required this.title,
    required this.subtitle,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 16, top: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 4,
                height: 19,
                decoration: BoxDecoration(
                  color: primaryRed,
                  borderRadius: BorderRadius.circular(8),
                ),
              ),
              const SizedBox(width: 9),
              Expanded(
                child: Text(
                  title,
                  style: const TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w800,
                    color: textDark,
                    letterSpacing: -0.2,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 5),
          Text(
            subtitle,
            style: const TextStyle(
              fontSize: 12,
              color: textMuted,
            ),
          ),
        ],
      ),
    );
  }
}

class _EmptyState extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;

  const _EmptyState({
    required this.icon,
    required this.title,
    required this.subtitle,
  });

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(30),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              padding: const EdgeInsets.all(22),
              decoration: BoxDecoration(
                color: primaryRed.withValues(alpha: 0.07),
                shape: BoxShape.circle,
              ),
              child: Icon(
                icon,
                size: 42,
                color: primaryRed,
              ),
            ),
            const SizedBox(height: 16),
            Text(
              title,
              style: const TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 7),
            Text(
              subtitle,
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: textMuted,
                fontSize: 12,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _StatusBadge extends StatelessWidget {
  final String status;

  const _StatusBadge({required this.status});

  @override
  Widget build(BuildContext context) {
    final value = status.toLowerCase();

    Color color = Colors.blueGrey;

    if (value == 'tersedia' || value == 'aktif') {
      color = Colors.green;
    } else if (value == 'ditugaskan' ||
        value == 'bertugas') {
      color = Colors.orange;
    } else if (value == 'perawatan') {
      color = Colors.red;
    }

    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: 11,
        vertical: 6,
      ),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        status,
        style: TextStyle(
          color: color,
          fontSize: 11,
          fontWeight: FontWeight.bold,
        ),
      ),
    );
  }
}

// ======================================================
// DASHBOARD ADMIN
// ======================================================

class _DashboardTab extends StatelessWidget {
  const _DashboardTab();

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
      stream: FirebaseFirestore.instance
          .collection('reports')
          .snapshots(),
      builder: (context, reportSnapshot) {
        return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
          stream: FirebaseFirestore.instance
              .collection('ambulances')
              .snapshots(),
          builder: (context, ambulanceSnapshot) {
            return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
              stream: FirebaseFirestore.instance
                  .collection('users')
                  .snapshots(),
              builder: (context, userSnapshot) {
                if (reportSnapshot.hasError ||
                    ambulanceSnapshot.hasError ||
                    userSnapshot.hasError) {
                  final errorMessages = <String>[];

                  if (reportSnapshot.hasError) {
                    errorMessages.add(
                      'Laporan: ${reportSnapshot.error}',
                    );
                  }
                  if (ambulanceSnapshot.hasError) {
                    errorMessages.add(
                      'Ambulans: ${ambulanceSnapshot.error}',
                    );
                  }
                  if (userSnapshot.hasError) {
                    errorMessages.add(
                      'Pengguna: ${userSnapshot.error}',
                    );
                  }

                  return Center(
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.all(20),
                      child: Container(
                        constraints: const BoxConstraints(maxWidth: 650),
                        padding: const EdgeInsets.all(20),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(
                            color: Colors.red.withValues(alpha: 0.2),
                          ),
                        ),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(
                              Icons.cloud_off_rounded,
                              color: Colors.red,
                              size: 38,
                            ),
                            const SizedBox(height: 12),
                            const Text(
                              'Gagal memuat dashboard',
                              style: TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.bold,
                                color: textDark,
                              ),
                            ),
                            const SizedBox(height: 10),
                            SelectableText(
                              errorMessages.join('\n\n'),
                              textAlign: TextAlign.left,
                              style: const TextStyle(
                                fontSize: 12,
                                color: Colors.red,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  );
                }

                if (!reportSnapshot.hasData ||
                    !ambulanceSnapshot.hasData ||
                    !userSnapshot.hasData) {
                  return const Center(
                    child: CircularProgressIndicator(
                      color: primaryRed,
                    ),
                  );
                }

                final reports = reportSnapshot.data!.docs;
                final ambulances = ambulanceSnapshot.data!.docs;
                final users = userSnapshot.data!.docs;

                final activeReports = reports.where((doc) {
                  final status = doc.data()['status']
                      ?.toString()
                      .toLowerCase();

                  return status != 'selesai' &&
                      status != 'dibatalkan';
                }).length;

                final availableAmbulances =
                    ambulances.where((doc) {
                  final status = doc.data()['status']
                      ?.toString()
                      .toLowerCase();

                  return status == 'tersedia' ||
                      status == 'available' ||
                      status == 'standby';
                }).length;

                final pelaporCount = users.where((doc) {
                  return doc.data()['role']
                          ?.toString()
                          .toLowerCase() ==
                      'pelapor';
                }).length;

                return ListView(
                  padding: const EdgeInsets.all(18),
                  children: [
                    // HEADER
                    Container(
                      padding: const EdgeInsets.all(22),
                      decoration: BoxDecoration(
                        gradient: const LinearGradient(
                          colors: [primaryRed, darkRed],
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                        ),
                        borderRadius: BorderRadius.circular(22),
                        border: Border.all(
                          color: Colors.white.withValues(alpha: 0.16),
                        ),
                        boxShadow: [
                          BoxShadow(
                            color: primaryRed.withValues(alpha: 0.2),
                            blurRadius: 15,
                            offset: const Offset(0, 7),
                          ),
                        ],
                      ),
                      child: Column(
                        crossAxisAlignment:
                            CrossAxisAlignment.start,
                        children: [
                          const Row(
                            children: [
                              Icon(
                                Icons.health_and_safety,
                                color: Colors.white,
                                size: 35,
                              ),
                              SizedBox(width: 10),
                              Text(
                                'AMBULANCE SYSTEM',
                                style: TextStyle(
                                  color: Colors.white,
                                  fontWeight: FontWeight.bold,
                                  letterSpacing: 1.2,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 22),
                          const Text(
                            'Selamat Datang, Admin!',
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 22,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          const SizedBox(height: 7),
                          Text(
                            'Pantau aktivitas dan kelola sistem layanan ambulans.',
                            style: TextStyle(
                              color: Colors.white.withValues(
                                alpha: 0.85,
                              ),
                              fontSize: 12,
                            ),
                          ),
                        ],
                      ),
                    ),

                    const SizedBox(height: 25),

                    const _SectionTitle(
                      title: 'Ringkasan Sistem',
                      subtitle: 'Statistik data secara real-time',
                    ),

                    GridView.count(
  crossAxisCount: MediaQuery.sizeOf(context).width >= 700 ? 3 : 2,
  crossAxisSpacing: 12,
  mainAxisSpacing: 12,
  childAspectRatio: MediaQuery.sizeOf(context).width >= 1000 ? 2.75 : (MediaQuery.sizeOf(context).width >= 700 ? 2.25 : 1.85),
  shrinkWrap: true,
  physics: const NeverScrollableScrollPhysics(),
  children: [
                        _MetricCard(
                          title: 'Total Pengguna',
                          value: users.length.toString(),
                          icon: Icons.people_alt_rounded,
                          color: Colors.blue,
                        ),
                        _MetricCard(
                          title: 'Pelapor',
                          value: pelaporCount.toString(),
                          icon: Icons.person_pin_circle,
                          color: Colors.teal,
                        ),
                        _MetricCard(
                          title: 'Total Laporan',
                          value: reports.length.toString(),
                          icon: Icons.assignment_rounded,
                          color: Colors.deepOrange,
                        ),
                        _MetricCard(
                          title: 'Laporan Aktif',
                          value: activeReports.toString(),
                          icon: Icons.warning_amber_rounded,
                          color: Colors.red,
                        ),
                        _MetricCard(
                          title: 'Ambulans Tersedia',
                          value: availableAmbulances.toString(),
                          icon: Icons.local_hospital_rounded,
                          color: Colors.green,
                        ),
                        _MetricCard(
                          title: 'Total Ambulans',
                          value: ambulances.length.toString(),
                          icon: Icons.airport_shuttle_rounded,
                          color: Colors.indigo,
                        ),
                      ],
                    ),

                    const SizedBox(height: 25),

                    const _SectionTitle(
                      title: 'Aktivitas Laporan',
                      subtitle: 'Laporan terbaru yang masuk',
                    ),

                    if (reports.isEmpty)
                      const _EmptyState(
                        icon: Icons.assignment_outlined,
                        title: 'Belum ada laporan',
                        subtitle:
                            'Laporan dari pengguna akan muncul di sini.',
                      )
                    else
                      ...reports.take(5).map((doc) {
                        final data = doc.data();

                        return Card(
                          elevation: 0,
                          color: Colors.white,
                          margin: const EdgeInsets.only(bottom: 10),
                          shape: RoundedRectangleBorder(
                            borderRadius:
                                BorderRadius.circular(15),
                          ),
                          child: ListTile(
                            leading: CircleAvatar(
                              backgroundColor:
                                  Colors.red.withValues(alpha: 0.1),
                              child: const Icon(
                                Icons.emergency,
                                color: primaryRed,
                              ),
                            ),
                            title: Text(
                              data['reporterName']?.toString() ??
                                  'Pelapor',
                              style: const TextStyle(
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            subtitle: Text(
                              data['location']?.toString() ??
                                  'Lokasi tidak tersedia',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                            trailing: _StatusBadge(
                              status: data['status']?.toString() ??
                                  'Menunggu',
                            ),
                          ),
                        );
                      }),
                  ],
                );
              },
            );
          },
        );
      },
    );
  }
}

class _MetricCard extends StatelessWidget {
  final String title;
  final String value;
  final IconData icon;
  final Color color;

  const _MetricCard({
    required this.title,
    required this.value,
    required this.icon,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(13),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: const Color(0xFFE7ECF4)),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF1D3557).withValues(alpha: 0.045),
            blurRadius: 16,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.11),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(icon, color: color, size: 19),
          ),
          Text(
            value,
            style: TextStyle(
              fontSize: 25,
              fontWeight: FontWeight.bold,
              color: color,
            ),
          ),
          Text(
            title,
            style: const TextStyle(
              fontSize: 11,
              color: textMuted,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}

// ======================================================
// MANAJEMEN PENGGUNA
// ======================================================

class _UsersTab extends StatelessWidget {
  const _UsersTab();

  Future<void> _changeRole(
    BuildContext context,
    String uid,
    String currentRole,
  ) async {
    String selectedRole = currentRole;

    final result = await showDialog<String>(
      context: context,
      builder: (dialogContext) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            return AlertDialog(
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(20),
              ),
              title: const Text('Ubah Role Pengguna'),
              content: DropdownButtonFormField<String>(
                initialValue: selectedRole,
                decoration: const InputDecoration(
                  labelText: 'Role pengguna',
                  border: OutlineInputBorder(),
                ),
                items: const [
                  DropdownMenuItem(
                    value: 'pelapor',
                    child: Text('Pelapor'),
                  ),
                  DropdownMenuItem(
                    value: 'operator',
                    child: Text('Operator'),
                  ),
                  DropdownMenuItem(
                    value: 'admin',
                    child: Text('Admin'),
                  ),
                ],
                onChanged: (value) {
                  if (value != null) {
                    setDialogState(
                      () => selectedRole = value,
                    );
                  }
                },
              ),
              actions: [
                TextButton(
                  onPressed: () =>
                      Navigator.pop(dialogContext),
                  child: const Text('Batal'),
                ),
                ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: primaryRed,
                    foregroundColor: Colors.white,
                  ),
                  onPressed: () {
                    Navigator.pop(
                      dialogContext,
                      selectedRole,
                    );
                  },
                  child: const Text('Simpan'),
                ),
              ],
            );
          },
        );
      },
    );

    if (result == null || result == currentRole) return;

    try {
      await FirebaseFirestore.instance
          .collection('users')
          .doc(uid)
          .update({'role': result});

      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Role berhasil diperbarui.'),
          ),
        );
      }
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Gagal mengubah role pengguna.'),
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
      stream: FirebaseFirestore.instance
          .collection('users')
          .snapshots(),
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return const Center(
            child: Text('Gagal memuat pengguna.'),
          );
        }

        if (!snapshot.hasData) {
          return const Center(
            child: CircularProgressIndicator(
              color: primaryRed,
            ),
          );
        }

        final users = snapshot.data!.docs;

        return ListView(
          padding: const EdgeInsets.all(18),
          children: [
            const _SectionTitle(
              title: 'Daftar Pengguna',
              subtitle: 'Kelola akun dan hak akses pengguna sistem.',
            ),
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: primaryRed.withValues(alpha: 0.07),
                borderRadius: BorderRadius.circular(15),
              ),
              child: Row(
                children: [
                  const Icon(
                    Icons.groups_rounded,
                    color: primaryRed,
                    size: 30,
                  ),
                  const SizedBox(width: 13),
                  const Expanded(
                    child: Text(
                      'Total pengguna terdaftar',
                      style: TextStyle(
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  Text(
                    users.length.toString(),
                    style: const TextStyle(
                      fontSize: 22,
                      fontWeight: FontWeight.bold,
                      color: primaryRed,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            if (users.isEmpty)
              const _EmptyState(
                icon: Icons.people_outline,
                title: 'Belum ada pengguna',
                subtitle: 'Data pengguna akan tampil di sini.',
              )
            else
              ...users.map((doc) {
                final data = doc.data();
                final name =
                    data['name'] ?? data['nama'] ?? 'Tanpa nama';
                final email = data['email'] ?? '-';
                final role =
                    data['role']?.toString() ?? 'pelapor';

                final roleColor = role == 'admin'
                    ? Colors.red
                    : role == 'operator'
                        ? Colors.blue
                        : Colors.teal;

                return Card(
                  elevation: 0,
                  color: Colors.white,
                  margin: const EdgeInsets.only(bottom: 12),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(17),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.all(13),
                    child: Row(
                      children: [
                        CircleAvatar(
                          radius: 25,
                          backgroundColor:
                              roleColor.withValues(alpha: 0.12),
                          child: Icon(
                            role == 'admin'
                                ? Icons.admin_panel_settings
                                : role == 'operator'
                                    ? Icons.support_agent
                                    : Icons.person,
                            color: roleColor,
                          ),
                        ),
                        const SizedBox(width: 13),
                        Expanded(
                          child: Column(
                            crossAxisAlignment:
                                CrossAxisAlignment.start,
                            children: [
                              Text(
                                name.toString(),
                                style: const TextStyle(
                                  fontWeight: FontWeight.bold,
                                  fontSize: 14,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                email.toString(),
                                style: const TextStyle(
                                  fontSize: 11,
                                  color: textMuted,
                                ),
                              ),
                              const SizedBox(height: 7),
                              Container(
                                padding:
                                    const EdgeInsets.symmetric(
                                  horizontal: 9,
                                  vertical: 4,
                                ),
                                decoration: BoxDecoration(
                                  color: roleColor.withValues(
                                    alpha: 0.1,
                                  ),
                                  borderRadius:
                                      BorderRadius.circular(20),
                                ),
                                child: Text(
                                  role.toUpperCase(),
                                  style: TextStyle(
                                    color: roleColor,
                                    fontSize: 9,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                        IconButton(
                          tooltip: 'Ubah role',
                          onPressed: () => _changeRole(
                            context,
                            doc.id,
                            role,
                          ),
                          icon: const Icon(
                            Icons.edit_outlined,
                            color: primaryRed,
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              }),
          ],
        );
      },
    );
  }
}

// ======================================================
// MANAJEMEN AMBULANS
// ======================================================

class _AmbulancesTab extends StatelessWidget {
  const _AmbulancesTab();

  String? _validateCoordinate(
    String? value, {
    required double min,
    required double max,
  }) {
    final number = double.tryParse(value?.trim() ?? '');

    if (number == null) {
      return 'Masukkan angka yang valid';
    }

    if (number < min || number > max) {
      return 'Koordinat di luar batas';
    }

    return null;
  }

  Future<void> _showAmbulanceForm(
    BuildContext context, {
    String? docId,
    Map<String, dynamic>? existing,
  }) async {
    final formKey = GlobalKey<FormState>();

    final nameController = TextEditingController(
      text: existing?['name']?.toString() ?? '',
    );

    final latitudeController = TextEditingController(
      text: (existing?['latitude'] ?? existing?['lat'])
              ?.toString() ??
          '',
    );

    final longitudeController = TextEditingController(
      text: (existing?['longitude'] ?? existing?['lng'])
              ?.toString() ??
          '',
    );

    String status =
        existing?['status']?.toString() ?? 'Tersedia';

    final saved = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            return AlertDialog(
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(20),
              ),
              title: Text(
                docId == null
                    ? 'Tambah Ambulans'
                    : 'Edit Ambulans',
              ),
              content: SingleChildScrollView(
                child: Form(
                  key: formKey,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      TextFormField(
                        controller: nameController,
                        decoration: const InputDecoration(
                          labelText: 'Nama ambulans',
                          prefixIcon: Icon(Icons.airport_shuttle),
                          border: OutlineInputBorder(),
                        ),
                        validator: (value) =>
                            value == null ||
                                    value.trim().isEmpty
                                ? 'Nama harus diisi'
                                : null,
                      ),
                      const SizedBox(height: 12),
                      TextFormField(
                        controller: latitudeController,
                        keyboardType:
                            const TextInputType.numberWithOptions(
                          decimal: true,
                          signed: true,
                        ),
                        decoration: const InputDecoration(
                          labelText: 'Latitude',
                          prefixIcon: Icon(Icons.location_on),
                          border: OutlineInputBorder(),
                        ),
                        validator: (value) =>
                            _validateCoordinate(
                          value,
                          min: -90,
                          max: 90,
                        ),
                      ),
                      const SizedBox(height: 12),
                      TextFormField(
                        controller: longitudeController,
                        keyboardType:
                            const TextInputType.numberWithOptions(
                          decimal: true,
                          signed: true,
                        ),
                        decoration: const InputDecoration(
                          labelText: 'Longitude',
                          prefixIcon: Icon(Icons.location_on),
                          border: OutlineInputBorder(),
                        ),
                        validator: (value) =>
                            _validateCoordinate(
                          value,
                          min: -180,
                          max: 180,
                        ),
                      ),
                      const SizedBox(height: 12),
                      DropdownButtonFormField<String>(
                        initialValue: status,
                        decoration: const InputDecoration(
                          labelText: 'Status ambulans',
                          border: OutlineInputBorder(),
                        ),
                        items: const [
                          DropdownMenuItem(
                            value: 'Tersedia',
                            child: Text('Tersedia'),
                          ),
                          DropdownMenuItem(
                            value: 'Ditugaskan',
                            child: Text('Ditugaskan'),
                          ),
                          DropdownMenuItem(
                            value: 'Perawatan',
                            child: Text('Perawatan'),
                          ),
                        ],
                        onChanged: (value) {
                          if (value != null) {
                            setDialogState(
                              () => status = value,
                            );
                          }
                        },
                      ),
                    ],
                  ),
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () =>
                      Navigator.pop(dialogContext, false),
                  child: const Text('Batal'),
                ),
                ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: primaryRed,
                    foregroundColor: Colors.white,
                  ),
                  onPressed: () {
                    if (formKey.currentState!.validate()) {
                      Navigator.pop(dialogContext, true);
                    }
                  },
                  child: const Text('Simpan'),
                ),
              ],
            );
          },
        );
      },
    );

    if (saved == true) {
      try {
        final latitude =
            double.parse(latitudeController.text.trim());
        final longitude =
            double.parse(longitudeController.text.trim());

        final data = <String, dynamic>{
          'name': nameController.text.trim(),
          'latitude': latitude,
          'longitude': longitude,
          'lat': latitude,
          'lng': longitude,
          'status': status,
          'updatedAt': FieldValue.serverTimestamp(),
        };

        if (docId == null) {
          data['createdAt'] = FieldValue.serverTimestamp();
          await FirebaseFirestore.instance
              .collection('ambulances')
              .add(data);
        } else {
          await FirebaseFirestore.instance
              .collection('ambulances')
              .doc(docId)
              .update(data);
        }

        if (context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Data ambulans berhasil disimpan.'),
            ),
          );
        }
      } catch (e) {
        if (context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Gagal menyimpan ambulans: $e'),
            ),
          );
        }
      }
    }

    nameController.dispose();
    latitudeController.dispose();
    longitudeController.dispose();
  }

  Future<void> _deleteAmbulance(
    BuildContext context,
    String id,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Hapus ambulans?'),
        content: const Text(
          'Data ambulans akan dihapus dari Firestore.',
        ),
        actions: [
          TextButton(
            onPressed: () =>
                Navigator.pop(dialogContext, false),
            child: const Text('Batal'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: primaryRed,
              foregroundColor: Colors.white,
            ),
            onPressed: () =>
                Navigator.pop(dialogContext, true),
            child: const Text('Hapus'),
          ),
        ],
      ),
    );

    if (confirmed != true) return;

    try {
      await FirebaseFirestore.instance
          .collection('ambulances')
          .doc(id)
          .delete();

      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Ambulans dihapus.')),
        );
      }
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Gagal menghapus ambulans.'),
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: backgroundColor,
      body: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
        stream: FirebaseFirestore.instance
            .collection('ambulances')
            .snapshots(),
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return const Center(
              child: Text('Gagal memuat data ambulans.'),
            );
          }

          if (!snapshot.hasData) {
            return const Center(
              child: CircularProgressIndicator(
                color: primaryRed,
              ),
            );
          }

          final ambulances = snapshot.data!.docs;

          return ListView(
            padding: const EdgeInsets.all(18),
            children: [
              const _SectionTitle(
                title: 'Armada Ambulans',
                subtitle:
                    'Kelola kendaraan dan lokasi armada ambulans.',
              ),
              if (ambulances.isEmpty)
                const _EmptyState(
                  icon: Icons.airport_shuttle_outlined,
                  title: 'Belum ada ambulans',
                  subtitle:
                      'Tambahkan data ambulans menggunakan tombol di bawah.',
                )
              else
                ...ambulances.map((doc) {
                  final data = doc.data();
                  final status =
                      data['status']?.toString() ?? 'Tersedia';

                  return Card(
                    elevation: 0,
                    color: Colors.white,
                    margin: const EdgeInsets.only(bottom: 13),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(17),
                    ),
                    child: Padding(
                      padding: const EdgeInsets.all(14),
                      child: Column(
                        children: [
                          Row(
                            children: [
                              Container(
                                padding: const EdgeInsets.all(12),
                                decoration: BoxDecoration(
                                  color: Colors.red.withValues(
                                    alpha: 0.08,
                                  ),
                                  borderRadius:
                                      BorderRadius.circular(14),
                                ),
                                child: const Icon(
                                  Icons.airport_shuttle_rounded,
                                  color: primaryRed,
                                  size: 27,
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment:
                                      CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      data['name']?.toString() ??
                                          'Ambulans',
                                      style: const TextStyle(
                                        fontWeight: FontWeight.bold,
                                        fontSize: 15,
                                      ),
                                    ),
                                    const SizedBox(height: 5),
                                    Text(
                                      'ID: ${doc.id}',
                                      style: const TextStyle(
                                        fontSize: 10,
                                        color: textMuted,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              PopupMenuButton<String>(
                                onSelected: (action) {
                                  if (action == 'edit') {
                                    _showAmbulanceForm(
                                      context,
                                      docId: doc.id,
                                      existing: data,
                                    );
                                  } else if (action == 'delete') {
                                    _deleteAmbulance(
                                      context,
                                      doc.id,
                                    );
                                  }
                                },
                                itemBuilder: (context) => const [
                                  PopupMenuItem(
                                    value: 'edit',
                                    child: Text('Edit'),
                                  ),
                                  PopupMenuItem(
                                    value: 'delete',
                                    child: Text('Hapus'),
                                  ),
                                ],
                              ),
                            ],
                          ),
                          const Divider(height: 25),
                          Row(
                            children: [
                              const Icon(
                                Icons.location_on_outlined,
                                size: 17,
                                color: textMuted,
                              ),
                              const SizedBox(width: 7),
                              Expanded(
                                child: Text(
                                  '${data['latitude'] ?? data['lat'] ?? '-'}, '
                                  '${data['longitude'] ?? data['lng'] ?? '-'}',
                                  style: const TextStyle(fontSize: 12),
                                ),
                              ),
                              _StatusBadge(status: status),
                            ],
                          ),
                        ],
                      ),
                    ),
                  );
                }),
            ],
          );
        },
      ),
      floatingActionButton: FloatingActionButton.extended(
        backgroundColor: primaryRed,
        foregroundColor: Colors.white,
        onPressed: () => _showAmbulanceForm(context),
        icon: const Icon(Icons.add),
        label: const Text('Tambah Ambulans'),
      ),
    );
  }
}

// ======================================================
// MANAJEMEN RUMAH SAKIT
// ======================================================

class _HospitalsTab extends StatelessWidget {
  const _HospitalsTab();

  Future<void> _showHospitalForm(
    BuildContext context, {
    String? docId,
    Map<String, dynamic>? existing,
  }) async {
    final formKey = GlobalKey<FormState>();

    final nameController = TextEditingController(
      text: existing?['name']?.toString() ?? '',
    );

    final addressController = TextEditingController(
      text: existing?['address']?.toString() ?? '',
    );

    final latitudeController = TextEditingController(
      text: existing?['latitude']?.toString() ?? '',
    );

    final longitudeController = TextEditingController(
      text: existing?['longitude']?.toString() ?? '',
    );

    final phoneController = TextEditingController(
      text: existing?['phone']?.toString() ?? '',
    );

    final saved = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
        ),
        title: Text(
          docId == null
              ? 'Tambah Rumah Sakit'
              : 'Edit Rumah Sakit',
        ),
        content: SingleChildScrollView(
          child: Form(
            key: formKey,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                _textInput(
                  nameController,
                  'Nama rumah sakit',
                  true,
                ),
                _textInput(
                  addressController,
                  'Alamat',
                  true,
                ),
                _textInput(
                  latitudeController,
                  'Latitude',
                  true,
                ),
                _textInput(
                  longitudeController,
                  'Longitude',
                  true,
                ),
                _textInput(
                  phoneController,
                  'Nomor telepon',
                  false,
                ),
              ],
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () =>
                Navigator.pop(dialogContext, false),
            child: const Text('Batal'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: primaryRed,
              foregroundColor: Colors.white,
            ),
            onPressed: () {
              if (formKey.currentState!.validate()) {
                Navigator.pop(dialogContext, true);
              }
            },
            child: const Text('Simpan'),
          ),
        ],
      ),
    );

    if (saved == true) {
      final latitude =
          double.tryParse(latitudeController.text.trim());
      final longitude =
          double.tryParse(longitudeController.text.trim());

      if (latitude == null ||
          longitude == null ||
          latitude < -90 ||
          latitude > 90 ||
          longitude < -180 ||
          longitude > 180) {
        if (context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text(
                'Latitude atau longitude tidak valid.',
              ),
            ),
          );
        }
      } else {
        try {
          final data = <String, dynamic>{
            'name': nameController.text.trim(),
            'address': addressController.text.trim(),
            'latitude': latitude,
            'longitude': longitude,
            'phone': phoneController.text.trim(),
            'updatedAt': FieldValue.serverTimestamp(),
          };

          if (docId == null) {
            data['createdAt'] = FieldValue.serverTimestamp();
            await FirebaseFirestore.instance
                .collection('hospitals')
                .add(data);
          } else {
            await FirebaseFirestore.instance
                .collection('hospitals')
                .doc(docId)
                .update(data);
          }

          if (context.mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(
                content: Text(
                  'Data rumah sakit berhasil disimpan.',
                ),
              ),
            );
          }
        } catch (e) {
          if (context.mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(
                content: Text(
                  'Gagal menyimpan rumah sakit.',
                ),
              ),
            );
          }
        }
      }
    }

    nameController.dispose();
    addressController.dispose();
    latitudeController.dispose();
    longitudeController.dispose();
    phoneController.dispose();
  }

  static Widget _textInput(
    TextEditingController controller,
    String label,
    bool required,
  ) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: TextFormField(
        controller: controller,
        keyboardType:
            label == 'Latitude' || label == 'Longitude'
                ? const TextInputType.numberWithOptions(
                    decimal: true,
                    signed: true,
                  )
                : TextInputType.text,
        decoration: InputDecoration(
          labelText: label,
          prefixIcon: Icon(
            label == 'Nama rumah sakit'
                ? Icons.local_hospital
                : label == 'Alamat'
                    ? Icons.location_on_outlined
                    : label == 'Nomor telepon'
                        ? Icons.phone
                        : Icons.pin_drop_outlined,
          ),
          border: const OutlineInputBorder(),
        ),
        validator: (value) {
          if (required &&
              (value == null || value.trim().isEmpty)) {
            return '$label harus diisi';
          }

          if (label == 'Latitude' || label == 'Longitude') {
            final number =
                double.tryParse(value?.trim() ?? '');

            if (number == null) {
              return 'Masukkan angka yang valid';
            }

            if (label == 'Latitude' &&
                (number < -90 || number > 90)) {
              return 'Latitude harus antara -90 dan 90';
            }

            if (label == 'Longitude' &&
                (number < -180 || number > 180)) {
              return 'Longitude harus antara -180 dan 180';
            }
          }

          return null;
        },
      ),
    );
  }

  Future<void> _deleteHospital(
    BuildContext context,
    String id,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Hapus rumah sakit?'),
        content: const Text(
          'Data rumah sakit akan dihapus dari sistem.',
        ),
        actions: [
          TextButton(
            onPressed: () =>
                Navigator.pop(dialogContext, false),
            child: const Text('Batal'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: primaryRed,
              foregroundColor: Colors.white,
            ),
            onPressed: () =>
                Navigator.pop(dialogContext, true),
            child: const Text('Hapus'),
          ),
        ],
      ),
    );

    if (confirmed != true) return;

    try {
      await FirebaseFirestore.instance
          .collection('hospitals')
          .doc(id)
          .delete();

      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Rumah sakit berhasil dihapus.'),
          ),
        );
      }
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Gagal menghapus rumah sakit.'),
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: backgroundColor,
      body: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
        stream: FirebaseFirestore.instance
            .collection('hospitals')
            .snapshots(),
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return const Center(
              child: Text('Gagal memuat data rumah sakit.'),
            );
          }

          if (!snapshot.hasData) {
            return const Center(
              child: CircularProgressIndicator(
                color: primaryRed,
              ),
            );
          }

          final hospitals = snapshot.data!.docs;

          return ListView(
            padding: const EdgeInsets.all(18),
            children: [
              const _SectionTitle(
                title: 'Daftar Rumah Sakit',
                subtitle:
                    'Kelola informasi fasilitas kesehatan tujuan ambulans.',
              ),
              if (hospitals.isEmpty)
                const _EmptyState(
                  icon: Icons.local_hospital_outlined,
                  title: 'Belum ada rumah sakit',
                  subtitle:
                      'Tambahkan data rumah sakit menggunakan tombol di bawah.',
                )
              else
                ...hospitals.map((doc) {
                  final data = doc.data();

                  return Card(
                    elevation: 0,
                    color: Colors.white,
                    margin: const EdgeInsets.only(bottom: 13),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(17),
                    ),
                    child: Padding(
                      padding: const EdgeInsets.all(14),
                      child: Row(
                        crossAxisAlignment:
                            CrossAxisAlignment.start,
                        children: [
                          Container(
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: Colors.blue.withValues(
                                alpha: 0.09,
                              ),
                              borderRadius:
                                  BorderRadius.circular(14),
                            ),
                            child: const Icon(
                              Icons.local_hospital_rounded,
                              color: Colors.blue,
                              size: 27,
                            ),
                          ),
                          const SizedBox(width: 13),
                          Expanded(
                            child: Column(
                              crossAxisAlignment:
                                  CrossAxisAlignment.start,
                              children: [
                                Text(
                                  data['name']?.toString() ??
                                      'Rumah Sakit',
                                  style: const TextStyle(
                                    fontWeight: FontWeight.bold,
                                    fontSize: 14,
                                  ),
                                ),
                                const SizedBox(height: 9),
                                _HospitalInfo(
                                  icon: Icons.location_on_outlined,
                                  text: data['address']?.toString() ??
                                      '-',
                                ),
                                const SizedBox(height: 6),
                                _HospitalInfo(
                                  icon: Icons.phone_outlined,
                                  text: data['phone']?.toString() ??
                                      '-',
                                ),
                                const SizedBox(height: 6),
                                _HospitalInfo(
                                  icon: Icons.pin_drop_outlined,
                                  text:
                                      '${data['latitude'] ?? '-'}, '
                                      '${data['longitude'] ?? '-'}',
                                ),
                              ],
                            ),
                          ),
                          PopupMenuButton<String>(
                            onSelected: (action) {
                              if (action == 'edit') {
                                _showHospitalForm(
                                  context,
                                  docId: doc.id,
                                  existing: data,
                                );
                              } else if (action == 'delete') {
                                _deleteHospital(
                                  context,
                                  doc.id,
                                );
                              }
                            },
                            itemBuilder: (context) => const [
                              PopupMenuItem(
                                value: 'edit',
                                child: Text('Edit'),
                              ),
                              PopupMenuItem(
                                value: 'delete',
                                child: Text('Hapus'),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  );
                }),
            ],
          );
        },
      ),
      floatingActionButton: FloatingActionButton.extended(
        backgroundColor: primaryRed,
        foregroundColor: Colors.white,
        onPressed: () => _showHospitalForm(context),
        icon: const Icon(Icons.add),
        label: const Text('Tambah Rumah Sakit'),
      ),
    );
  }
}

class _HospitalInfo extends StatelessWidget {
  final IconData icon;
  final String text;

  const _HospitalInfo({
    required this.icon,
    required this.text,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Icon(icon, size: 14, color: textMuted),
        const SizedBox(width: 7),
        Expanded(
          child: Text(
            text,
            style: const TextStyle(
              fontSize: 11,
              color: textMuted,
            ),
          ),
        ),
      ],
    );
  }
}
