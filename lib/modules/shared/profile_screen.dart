import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:intl/intl.dart';
import '../../core/blocs/auth/auth_bloc.dart';
import '../../core/theme/app_colors.dart';
import '../shared/widgets/app_screen_wrapper.dart';

class ProfileScreen extends StatelessWidget {
  const ProfileScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final state = context.read<AuthBloc>().state;
    if (state is! AuthAuthenticated) return const SizedBox();
    final user = state.user;

    return AppScreenWrapper(
      title: 'My Profile',
      showBack: true,
      body: Column(
        children: [
          // Avatar
          Center(
            child: Stack(
              children: [
                CircleAvatar(
                  radius: 50,
                  backgroundColor: AppColors.primarySurface,
                  backgroundImage: user.photoUrl != null ? NetworkImage(user.photoUrl!) : null,
                  child: user.photoUrl == null
                      ? Text(user.firstName[0].toUpperCase(),
                          style: const TextStyle(fontSize: 36, fontWeight: FontWeight.bold, color: AppColors.primary))
                      : null,
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          Text(user.fullName, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 22)),
          const SizedBox(height: 4),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
            decoration: BoxDecoration(
              color: AppColors.primarySurface,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Text(user.role.toUpperCase(), style: const TextStyle(color: AppColors.primary, fontWeight: FontWeight.w600, fontSize: 12)),
          ),
          const SizedBox(height: 24),
          // Info cards
          _InfoTile(icon: Icons.phone, label: 'Phone', value: user.phone),
          if (user.address != null) _InfoTile(icon: Icons.location_on, label: 'Address', value: user.address!),
          _InfoTile(icon: Icons.wc, label: 'Gender', value: user.gender),
          _InfoTile(icon: Icons.calendar_today, label: 'Member since', value: DateFormat('dd MMM yyyy').format(user.createdAt)),
          if (user.salary > 0) _InfoTile(icon: Icons.money, label: 'Salary', value: NumberFormat('#,##0 UGX').format(user.salary)),
        ],
      ),
    );
  }
}

class _InfoTile extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;
  const _InfoTile({required this.icon, required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      child: ListTile(
        leading: Icon(icon, color: AppColors.primary),
        title: Text(label, style: const TextStyle(fontSize: 12, color: AppColors.grey500)),
        subtitle: Text(value, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 15)),
      ),
    );
  }
}