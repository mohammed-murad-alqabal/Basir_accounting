import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void expectLocalMarkdownLinksResolve(File document, String text) {
  final linkPattern = RegExp(r'\]\(([^)]+)\)');
  for (final match in linkPattern.allMatches(text)) {
    final target = match.group(1)!;
    final uri = Uri.tryParse(target);
    if (uri == null || uri.hasScheme || target.startsWith('#')) continue;

    final linkPath = uri.path;
    if (linkPath.isEmpty) continue;

    final resolvedPath = File(
      '${document.parent.path}/$linkPath',
    ).absolute.path;
    expect(
      FileSystemEntity.typeSync(resolvedPath),
      isNot(FileSystemEntityType.notFound),
      reason: 'Broken local link in ${document.path}: $target',
    );
  }
}

void main() {
  test('documentation register and historical banners satisfy BKIP P4 contract', () {
    final register = File('docs/00-governance/DOCUMENTATION_REGISTER.md');
    final migrationPlan = File(
      'docs/reports/audits/bkip-2026-08/P4_DOCUMENTATION_MIGRATION_PLAN_2026-08.md',
    );
    final historicalDocuments = <File>[
      File(
        'docs/reports/audits/bkip-2026-08/QUALITY_GATE_BASELINE_2026-08-13.md',
      ),
      File(
        'docs/reports/audits/bkip-2026-08/TEST_RUNNER_STABILITY_INCIDENT_2026-08-13.md',
      ),
      File('docs/reports/project-status/PROJECT_STATUS.md'),
    ];
    final atlasRegister = File('docs/02-domain/ATLAS_FEATURE_REGISTER.md');
    final atlasIndex = File(
      'docs/specs/active/basir_master_specification/08_FORENSIC_ATLAS_INDEX.md',
    );

    expect(register.existsSync(), isTrue);
    expect(migrationPlan.existsSync(), isTrue);
    expect(atlasRegister.existsSync(), isTrue);
    expect(atlasIndex.existsSync(), isTrue);

    final registerText = register.readAsStringSync();
    expect(registerText, contains('**document_id:** GOV-DOC-001'));
    expect(registerText, contains('**status:** DRAFT'));
    expect(registerText, contains('Pending formal repository owner approval'));
    expect(
      RegExp(
        r'\*\*last_verified_sha:\*\* `[0-9a-f]{40}`',
      ).hasMatch(registerText),
      isTrue,
    );
    expect(registerText, contains('لا يحذف هذا السجل'));

    final migrationText = migrationPlan.readAsStringSync();
    expect(migrationText, contains('MOVE'));
    expect(migrationText, contains('MERGE'));
    expect(migrationText, contains('ARCHIVE'));
    expect(migrationText, contains('خطة هجرة وليست تصريح حذف'));
    expect(
      migrationText,
      contains('لا تنفذ أي `git mv` أو `MERGE` أو حذف أو إعادة تصنيف نهائي'),
    );
    expect(migrationText, contains('22 رابطًا صالحًا و8 روابط مكسورة'));
    expect(migrationText, contains('`KEEP`: pointer تشغيلي'));
    expect(migrationText, contains('`KEEP` للجذري؛ لا حذف'));
    expect(migrationText, contains('9e255370b46ff9aad8d0c7cc8ee3cefe546620be'));
    expect(migrationText, contains('159a7ca3f4eede3bb7c519daebd45e63c0e01f4d'));
    expect(migrationText, contains('أو يضيف لها `approved_by`'));
    expect(migrationText, contains('تاريخ تحقق جديدًا'));
    expect(migrationText, contains('`MERGE-P4-001` و`MERGE-P4-002`'));
    expect(File('.kiro/FINAL_STATUS.md').existsSync(), isFalse);
    expect(File('.kiro/BLUEPRINT_STATUS.md').existsSync(), isFalse);
    expect(File('docs/status/PROJECT_STATUS.md').existsSync(), isFalse);

    final decisionRows = migrationText
        .split('\n')
        .where(
          (line) =>
              RegExp(
                r'\| `(MOVE|ARCHIVE|MERGE|RECLASSIFY)-P4-[0-9]+`',
              ).hasMatch(line) &&
              (line.contains('PENDING_REVIEW') ||
                  line.contains('KEEP_APPROVED')),
        )
        .toList();
    expect(decisionRows, hasLength(9));
    final pendingRows = decisionRows
        .where((row) => row.contains('PENDING_REVIEW'))
        .toList();
    expect(pendingRows, hasLength(7));
    for (final row in pendingRows) {
      expect(row, isNot(contains('APPROVED')));
      expect(row, isNot(contains('CANONICAL-ACTIVE')));
    }

    final keepRows = decisionRows
        .where((row) => row.contains('KEEP_APPROVED'))
        .toList();
    expect(keepRows, hasLength(2));
    expect(keepRows.any((row) => row.contains('MERGE-P4-003')), isTrue);
    expect(keepRows.any((row) => row.contains('MERGE-P4-005')), isTrue);

    final indexRow = migrationText
        .split('\n')
        .firstWhere((line) => line.contains('`INDEX-P4-001`'));
    expect(indexRow, contains('DRAFT'));

    expectLocalMarkdownLinksResolve(register, registerText);
    expectLocalMarkdownLinksResolve(migrationPlan, migrationText);
    expectLocalMarkdownLinksResolve(
      atlasRegister,
      atlasRegister.readAsStringSync(),
    );
    expectLocalMarkdownLinksResolve(atlasIndex, atlasIndex.readAsStringSync());

    for (final document in historicalDocuments) {
      expect(document.existsSync(), isTrue);
      final text = document.readAsStringSync();
      expect(text, contains('historical_as_of_date'));
      expect(text, contains('historical_as_of_sha'));
      expect(text, contains('**not_current_source_of_truth:** true'));
      expect(
        RegExp(
          r'\*\*historical_as_of_sha:\*\* `?(?:[0-9a-f]{40}|unknown)`?',
        ).hasMatch(text),
        isTrue,
      );
    }
  });
}
