/// Static commercial-release checklist (no Flutter binding required).
///
/// Run: `dart run tool/validate_release.dart`
library;

import 'dart:io';

void main() {
  final root = Directory.current;
  final failures = <String>[];
  final warnings = <String>[];

  void requireFile(String rel, {bool warnOnly = false}) {
    final f = File('${root.path}/$rel');
    if (!f.existsSync()) {
      final msg = 'Missing $rel';
      if (warnOnly) {
        warnings.add(msg);
      } else {
        failures.add(msg);
      }
    }
  }

  requireFile('lib/release/app_release_info.dart');
  requireFile('lib/services/release/license_service.dart');
  requireFile('lib/services/release/diagnostics_service.dart');
  requireFile('lib/services/release/onboarding_service.dart');
  requireFile('lib/widgets/studio/release_panel.dart');
  requireFile('lib/widgets/release/onboarding_gate.dart');
  requireFile('android/key.properties.example');
  requireFile('android/app/src/main/res/xml/network_security_config.xml');
  requireFile('docs/RELEASE.md');
  requireFile('android/key.properties', warnOnly: true);

  final gradle = File('${root.path}/android/app/build.gradle.kts').readAsStringSync();
  if (!gradle.contains('namespace = "com.labkot.pos"')) {
    failures.add('Android namespace is not com.labkot.pos');
  }
  if (!gradle.contains('LABKOT_REQUIRE_RELEASE_KEYSTORE')) {
    failures.add('Gradle missing LABKOT_REQUIRE_RELEASE_KEYSTORE gate');
  }

  final pubspec = File('${root.path}/pubspec.yaml').readAsStringSync();
  if (!pubspec.contains('LabKOT')) {
    warnings.add('pubspec description should mention LabKOT');
  }

  final iosProj =
      File('${root.path}/ios/Runner.xcodeproj/project.pbxproj').readAsStringSync();
  if (iosProj.contains('com.example')) {
    failures.add('iOS bundle still contains com.example');
  }
  final macProj =
      File('${root.path}/macos/Runner.xcodeproj/project.pbxproj').readAsStringSync();
  if (macProj.contains('com.example')) {
    failures.add('macOS project still contains com.example');
  }

  final mac = File('${root.path}/macos/Runner/Configs/AppInfo.xcconfig')
      .readAsStringSync();
  if (!mac.contains('com.labkot.pos')) {
    failures.add('macOS bundle id is not com.labkot.pos');
  }
  final macInfo = File('${root.path}/macos/Runner/Info.plist').readAsStringSync();
  if (!macInfo.contains('NSLocalNetworkUsageDescription')) {
    failures.add('macOS Info.plist missing NSLocalNetworkUsageDescription');
  }

  final winMain = File('${root.path}/windows/runner/main.cpp').readAsStringSync();
  if (winMain.contains('L"restaurant_pos"')) {
    failures.add('Windows window title is still restaurant_pos');
  }
  if (!winMain.contains('LabKOTCounterSingleton')) {
    failures.add('Windows runner missing LabKOT Counter single-instance mutex');
  }
  if (!winMain.contains('L"LabKOT Counter"')) {
    failures.add('Windows window title is not LabKOT Counter');
  }

  requireFile('installer/windows/labkot_counter.iss');
  requireFile('installer/windows/firewall.ps1');
  requireFile('tool/build_windows_counter.ps1');
  requireFile('docs/WINDOWS_COUNTER.md');
  requireFile('.github/workflows/windows-counter.yml');

  final iss = File('${root.path}/installer/windows/labkot_counter.iss').readAsStringSync();
  if (!iss.contains('AppName={#MyAppName}') && !iss.contains('#define MyAppName "LabKOT Counter"')) {
    failures.add('Inno Setup AppName is not LabKOT Counter');
  }
  if (!iss.contains('LabKOT Counter')) {
    failures.add('Inno Setup script missing LabKOT Counter product name');
  }
  if (iss.contains('[UninstallDelete]') &&
      iss.contains(r'{localappdata}\LabKOT\Counter')) {
    failures.add('Inno Setup must not auto-delete %LOCALAPPDATA%\\LabKOT\\Counter');
  }
  if (!iss.contains('firewall.ps1')) {
    failures.add('Inno Setup missing firewall helper wiring');
  }
  if (!iss.contains('Flags: unchecked') || !iss.contains('autostart')) {
    failures.add('Inno Setup missing unchecked auto-start task');
  }

  final fw = File('${root.path}/installer/windows/firewall.ps1').readAsStringSync();
  if (!fw.contains('LabKOT Counter HTTP') ||
      !fw.contains('8765') ||
      !fw.contains('8766') ||
      !fw.contains('profile=private')) {
    failures.add('firewall.ps1 must allow TCP 8765 / UDP 8766 on Private only');
  }

  final winBuildPath = File('${root.path}/tool/build_windows_counter.ps1');
  final winBuildBytes = winBuildPath.readAsBytesSync();
  for (final b in winBuildBytes) {
    if (b > 127) {
      failures.add(
        'tool/build_windows_counter.ps1 must be ASCII-only (no UTF-8 BOM or Unicode punctuation)',
      );
      break;
    }
  }
  final winBuild = winBuildPath.readAsStringSync();
  if (!winBuild.contains('flutter build windows --release -t lib/main_billing.dart')) {
    failures.add('Windows build script must use -t lib/main_billing.dart');
  }
  if (winBuild.contains('flutter build windows --release\n') &&
      !winBuild.contains('-t lib/main_billing.dart')) {
    failures.add('Windows build must not use default Waiter main.dart');
  }

  final wf =
      File('${root.path}/.github/workflows/windows-counter.yml').readAsStringSync();
  if (!wf.contains('windows-latest')) {
    failures.add('Windows Counter workflow must use windows-latest');
  }
  if (!wf.contains("github.event.pull_request.head.sha || github.sha")) {
    failures.add(
      'Windows Counter workflow must check out the pushed commit (github.sha / PR head)',
    );
  }
  if (!wf.contains('non_ascii_count')) {
    failures.add(
      'Windows Counter workflow must print script encoding diagnostics before invocation',
    );
  }
  if (!wf.contains('tool/build_windows_counter.ps1')) {
    failures.add('Windows Counter workflow must run tool/build_windows_counter.ps1');
  }
  if (!wf.contains('Parser]::ParseFile')) {
    failures.add('Windows Counter workflow must syntax-check build_windows_counter.ps1');
  }
  if (!wf.contains('LabKOT Counter Setup.exe')) {
    failures.add('Windows Counter workflow must upload LabKOT Counter Setup.exe');
  }

  final webIndex = File('${root.path}/web/index.html').readAsStringSync();
  if (webIndex.contains('A new Flutter project')) {
    failures.add('web/index.html still has Flutter template description');
  }
  if (!webIndex.contains('apple-mobile-web-app-title" content="LabKOT"')) {
    failures.add('web/index.html apple-mobile-web-app-title is not LabKOT');
  }

  stdout.writeln('LabKOT release validation');
  for (final w in warnings) {
    stdout.writeln('  WARN  $w');
  }
  for (final f in failures) {
    stdout.writeln('  FAIL  $f');
  }
  if (failures.isEmpty) {
    stdout.writeln('  OK    ${warnings.isEmpty ? 'all checks passed' : 'passed with warnings'}');
    exit(0);
  }
  exit(1);
}
