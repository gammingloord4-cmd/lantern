import 'package:auto_route/annotations.dart';
import 'package:auto_size_text/auto_size_text.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:lantern/core/common/common.dart';
import 'package:lantern/core/widgets/split_tunneling_tile.dart';
import 'package:lantern/core/widgets/switch_button.dart';
import 'package:lantern/features/helpers/personal_proxy_invite.dart';
import 'package:lantern/features/helpers/provider/helpers_notifier.dart';
import 'package:lantern/features/home/provider/radiance_settings_providers.dart';
import 'package:lantern/features/split_tunneling/provider/split_tunnel_notifier.dart';

@RoutePage(name: 'VPNSetting')
class VPNSetting extends HookConsumerWidget {
  const VPNSetting({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return BaseScreen(
      title: 'vpn_settings'.i18n,
      body: _buildBody(context, ref),
    );
  }

  Widget _buildBody(BuildContext context, WidgetRef ref) {
    final textTheme = Theme.of(context).textTheme;
    final isUserPro = ref.watch(isUserProProvider);
    final isPrivateServerFound = ref.watch(isPrivateServerFoundProvider);
    final showSplitTunneling = PlatformUtils.supportsSplitTunneling;
    final splitTunnel = showSplitTunneling
        ? ref.watch(splitTunnelProvider)
        : null;
    // Manage Private Locations hides its Personal Proxies tab on TV, so the
    // tab alone does not earn the row there.
    final personalProxies =
        ref.watch(personalProxiesTabVisibleProvider) &&
        !PlatformUtils.isTv;
    // Not in the TV shell, where the invite flow has no entry points.
    final invites =
        ref.watch(helperInvitesAvailableProvider) &&
        !PlatformUtils.isTv;
    final routingMode = ref.watch(
      radianceSettingsProvider.select((s) => s.routingMode),
    );
    final blockAds = ref.watch(
      radianceSettingsProvider.select((s) => s.blockAds),
    );
    final telemetryConsent = ref.watch(
      radianceSettingsProvider.select((s) => s.telemetry),
    );
    final proxyOnly = ref.watch(
      radianceSettingsProvider.select((s) => s.proxyOnly),
    );
    final proxyPort = ref.watch(
      radianceSettingsProvider.select((s) => s.proxyPort),
    );
    final proxyAddress = '127.0.0.1:$proxyPort';

    Future<void> setProxyOnly(bool value) async {
      final result = await ref
          .read(radianceSettingsProvider.notifier)
          .setProxyOnly(value);
      if (!context.mounted) return;
      result.fold(
        (_) => context.showSnackBar('failed_to_update_proxy_only'.i18n),
        (_) {},
      );
    }

    Future<void> editProxyPort() async {
      final controller = TextEditingController(text: '$proxyPort');
      final entered = await showDialog<int>(
        context: context,
        builder: (dialogContext) {
          String? errorText;
          return StatefulBuilder(
            builder: (dialogContext, setDialogState) => AlertDialog(
              title: Text('proxy_port_label'.i18n),
              content: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  TextField(
                    controller: controller,
                    keyboardType: TextInputType.number,
                    inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                    maxLength: 5,
                    decoration: InputDecoration(
                      hintText: 'proxy_port_hint'.i18n,
                      errorText: errorText,
                    ),
                  ),
                ],
              ),
              actions: [
                TextButton(
                  onPressed: () =>
                      Navigator.of(dialogContext).pop(defaultProxyPort),
                  child: Text('proxy_port_reset'.i18n),
                ),
                TextButton(
                  onPressed: () => Navigator.of(dialogContext).pop(),
                  child: Text('cancel'.i18n),
                ),
                TextButton(
                  onPressed: () {
                    final parsed = int.tryParse(controller.text.trim());
                    if (parsed == null || parsed < 1024 || parsed > 65535) {
                      setDialogState(() {
                        errorText = 'proxy_port_invalid'.i18n;
                      });
                      return;
                    }
                    Navigator.of(dialogContext).pop(parsed);
                  },
                  child: Text('proxy_port_save'.i18n),
                ),
              ],
            ),
          );
        },
      );
      controller.dispose();
      if (entered == null || entered == proxyPort || !context.mounted) return;
      final result = await ref
          .read(radianceSettingsProvider.notifier)
          .setProxyPort(entered);
      if (!context.mounted) return;
      result.fold(
        (_) => context.showSnackBar('failed_to_update_proxy_port'.i18n),
        (_) => context.showSnackBar('proxy_port_saved'.i18n.fill([entered])),
      );
    }
    return ListView(
      key: const Key('vpn_setting.list'),
      padding: const EdgeInsets.all(0),
      shrinkWrap: true,
      children: <Widget>[
        AppCard(
          padding: EdgeInsets.zero,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              AppTile(
                label: 'server_locations'.i18n,
                icon: AppImagePaths.location,
                trailing: AppImage(
                  path: AppImagePaths.arrowForward,
                  height: 20,
                ),
                onPressed: () {
                  appRouter.push(const ServerSelection());
                },
              ),
              DividerSpace(),
              SplitTunnelingTile(
                label: 'routing_mode'.i18n,
                icon: AppImagePaths.route,
                actionText: routingMode.label(),
                onPressed: () => appRouter.push(const SmartRouting()),
              ),
              DividerSpace(),
              if (PlatformUtils.isDesktop || PlatformUtils.isAndroid) ...[
                AppTile(
                  tileKey: const Key('vpn_setting.proxy_only'),
                  label: 'proxy_only_mode'.i18n,
                  subtitle: Text(
                    'proxy_only_mode_subtitle'.i18n,
                    style: textTheme.labelMedium!.copyWith(
                      color: context.textTertiary,
                      letterSpacing: 0.0,
                    ),
                  ),
                  icon: Icons.lan_outlined,
                  trailing: SwitchButton(
                    value: proxyOnly,
                    onChanged: (value) => setProxyOnly(value ?? false),
                  ),
                  onPressed: () => setProxyOnly(!proxyOnly),
                ),
                if (proxyOnly) ...[
                  DividerSpace(),
                  AppTile(
                    tileKey: const Key('vpn_setting.proxy_only_address'),
                    label: 'proxy_only_address'.i18n,
                    subtitle: Text(
                      proxyAddress,
                      style: textTheme.labelMedium!.copyWith(
                        color: context.textSecondary,
                        letterSpacing: 0.0,
                      ),
                    ),
                    icon: Icons.copy_outlined,
                    onPressed: () {
                      Clipboard.setData(ClipboardData(text: proxyAddress));
                      context.showSnackBar('proxy_address_copied'.i18n);
                    },
                  ),
                  DividerSpace(),
                  AppTile(
                    tileKey: const Key('vpn_setting.proxy_port'),
                    label: 'proxy_port_label'.i18n,
                    subtitle: Text(
                      '$proxyPort',
                      style: textTheme.labelMedium!.copyWith(
                        color: context.textSecondary,
                        letterSpacing: 0.0,
                      ),
                    ),
                    icon: Icons.tune_outlined,
                    trailing: const Icon(Icons.edit_outlined, size: 18),
                    onPressed: editProxyPort,
                  ),
                ],
                DividerSpace(),
              ],
              if (showSplitTunneling) ...[
                SplitTunnelingTile(
                  label: 'split_tunneling'.i18n,
                  icon: AppImagePaths.callSpilt,
                  actionText: splitTunnelLabel(splitTunnel),
                  onPressed: () => appRouter.push(const SplitTunneling()),
                ),
                DividerSpace(),
              ],
            ],
          ),
        ),
        SizedBox(height: 16),
        AppCard(
          padding: EdgeInsets.zero,
          child: AppTile(
            label: 'block_ads'.i18n,
            subtitle: Text(
              'only_active'.i18n,
              style: textTheme.labelMedium!.copyWith(
                color: context.textTertiary,
                letterSpacing: 0.0,
              ),
            ),
            icon: AppImagePaths.blockAds,
            trailing: SwitchButton(
              value: blockAds,
              onChanged: (bool? value) {
                if (!isUserPro) {
                  appRouter.push(Plans());
                  return;
                }
                ref
                    .read(radianceSettingsProvider.notifier)
                    .setBlockAds(value ?? false);
              },
            ),
            onPressed: () {
              if (!isUserPro) {
                appRouter.push(Plans());
                return;
              }
              ref
                  .read(radianceSettingsProvider.notifier)
                  .setBlockAds(!blockAds);
            },
          ),
        ),
        // The "Share My Connection" entry that used to push a SmC
        // screen from here moved to a top-level Unbounded tab in the
        // Home shell — see lib/features/home/home.dart. Toggling peer
        // share now happens inside that tab.
        SizedBox(height: 16),
        AppCard(
          padding: EdgeInsets.zero,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // Where helper invites are offered (censored regions).
              if (invites) ...[
                AppTile(
                  tileKey: const Key('vpn_setting.invite_personal_proxy'),
                  label: 'invite_personal_proxy'.i18n,
                  icon: AppImagePaths.personAdd,
                  trailing: AppImage(
                    path: AppImagePaths.arrowForward,
                    height: 20,
                  ),
                  onPressed: () => startPersonalProxyInvite(context, ref),
                ),
                DividerSpace(),
              ],
              AppTile(
                label: 'setup_private_server'.i18n,
                icon: AppImagePaths.server,
                trailing: AppImage(
                  path: AppImagePaths.arrowForward,
                  height: 20,
                ),
                onPressed: () => appRouter.push(const PrivateServerSetup()),
              ),
              DividerSpace(),
              AppTile(
                label: 'join_private_server'.i18n,
                icon: AppImagePaths.joinServer,
                trailing: AppImage(
                  path: AppImagePaths.arrowForward,
                  height: 20,
                ),
                onPressed: () => appRouter.push(JoinPrivateServer()),
              ),
              DividerSpace(),
              if (isPrivateServerFound || personalProxies)
                AppTile(
                  tileKey: const Key('vpn_setting.manage_private_locations'),
                  label: 'manage_private_locations'.i18n,
                  icon: AppImagePaths.settingServer,
                  trailing: AppImage(
                    path: AppImagePaths.arrowForward,
                    height: 20,
                  ),
                  onPressed: () => appRouter.push(const ManagePrivateServer()),
                ),
            ],
          ),
        ),
        DividerSpace(),
        SizedBox(height: 16),
        AppCard(
          padding: EdgeInsets.zero,
          child: AppTile(
            minHeight: PlatformUtils.isWindows ? 82.0 : 72.0,
            label: 'anonymous_usage_data'.i18n,
            icon: AppImagePaths.assessment,
            subtitle: AutoSizeText(
              'helps_improve_lantern_performance'.i18n,
              minFontSize: 12,
              maxFontSize: 12,
              maxLines: 2,
              style: textTheme.labelMedium!.copyWith(
                color: context.textTertiary,
                letterSpacing: 0.0,
              ),
            ),
            trailing: SwitchButton(
              value: telemetryConsent,
              onChanged: (value) {
                appLogger.info('Anonymous usage data consent changed: $value');
                ref.read(radianceSettingsProvider.notifier).setTelemetry(value);
              },
            ),
          ),
        ),
      ],
    );
  }
}
