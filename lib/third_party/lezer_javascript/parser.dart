// Parser configuration from codemirror_flutter 0.1.1 (MIT).
// The copied grammar tables and tokenizers are used here without editor extensions.

import 'package:lezer/lezer.dart';

import 'parser_data.dart';
import 'tokens.dart';

final LRParserImpl jsParser = LRParserImpl.deserialize(
  ParserSpec(
    version: 14,
    states: jsParserStates,
    stateData: jsParserStateData,
    goto: jsParserGoto,
    nodeNames: jsParserNodeNames,
    maxTerm: 380,
    nodeProps: jsParserNodeProps,
    skippedNodes: [0, 5, 6, 278],
    repeatNodeCount: 37,
    tokenData: jsParserTokenData,
    tokenizers: [
      noSemicolon,
      noSemicolonType,
      operatorToken,
      jsx,
      2,
      3,
      4,
      5,
      6,
      7,
      8,
      9,
      10,
      11,
      12,
      13,
      14,
      insertSemicolon,
      LocalTokenGroup(jsLocalTokenData1, 141, 340),
      LocalTokenGroup(jsLocalTokenData2, 25, 323),
    ],
    topRules: {
      'Script': (0, 7),
      'SingleExpression': (1, 276),
      'SingleClassItem': (2, 277),
    },
    dialects: {'jsx': 0, 'ts': 15175},
    dynamicPrecedences: {80: 1, 82: 1, 94: 1, 169: 1, 199: 1},
    specialized: jsParserSpecialized,
    tokenPrec: 15201,
  ),
);
