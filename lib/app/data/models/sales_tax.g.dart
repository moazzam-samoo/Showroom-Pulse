// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'sales_tax.dart';

// **************************************************************************
// IsarCollectionGenerator
// **************************************************************************

// coverage:ignore-file
// ignore_for_file: duplicate_ignore, non_constant_identifier_names, constant_identifier_names, invalid_use_of_protected_member, unnecessary_cast, prefer_const_constructors, lines_longer_than_80_chars, require_trailing_commas, inference_failure_on_function_invocation, unnecessary_parenthesis, unnecessary_raw_strings, unnecessary_null_checks, join_return_with_assignment, prefer_final_locals, avoid_js_rounded_ints, avoid_positional_boolean_parameters, always_specify_types, experimental_member_use

extension GetTaxConfigCollection on Isar {
  IsarCollection<TaxConfig> get taxConfigs => this.collection();
}

const TaxConfigSchema = CollectionSchema(
  name: r'TaxConfig',
  id: -6321420497627122651,
  properties: {
    r'branchId': PropertySchema(
      id: 0,
      name: r'branchId',
      type: IsarType.string,
    ),
    r'enabled': PropertySchema(
      id: 1,
      name: r'enabled',
      type: IsarType.bool,
    ),
    r'mode': PropertySchema(
      id: 2,
      name: r'mode',
      type: IsarType.string,
      enumMap: _TaxConfigmodeEnumValueMap,
    ),
    r'nextNumber': PropertySchema(
      id: 3,
      name: r'nextNumber',
      type: IsarType.long,
    ),
    r'rules': PropertySchema(
      id: 4,
      name: r'rules',
      type: IsarType.objectList,
      target: r'TaxRule',
    ),
    r'series': PropertySchema(
      id: 5,
      name: r'series',
      type: IsarType.string,
    ),
    r'strn': PropertySchema(
      id: 6,
      name: r'strn',
      type: IsarType.string,
    ),
    r'uid': PropertySchema(
      id: 7,
      name: r'uid',
      type: IsarType.string,
    )
  },
  estimateSize: _taxConfigEstimateSize,
  serialize: _taxConfigSerialize,
  deserialize: _taxConfigDeserialize,
  deserializeProp: _taxConfigDeserializeProp,
  idName: r'id',
  indexes: {
    r'uid': IndexSchema(
      id: 8193695471701937315,
      name: r'uid',
      unique: false,
      replace: false,
      properties: [
        IndexPropertySchema(
          name: r'uid',
          type: IndexType.hash,
          caseSensitive: true,
        )
      ],
    )
  },
  links: {},
  embeddedSchemas: {r'TaxRule': TaxRuleSchema},
  getId: _taxConfigGetId,
  getLinks: _taxConfigGetLinks,
  attach: _taxConfigAttach,
  version: '3.4.1',
);

int _taxConfigEstimateSize(
  TaxConfig object,
  List<int> offsets,
  Map<Type, List<int>> allOffsets,
) {
  var bytesCount = offsets.last;
  bytesCount += 3 + object.branchId.length * 3;
  {
    final value = object.mode;
    if (value != null) {
      bytesCount += 3 + value.name.length * 3;
    }
  }
  bytesCount += 3 + object.rules.length * 3;
  {
    final offsets = allOffsets[TaxRule]!;
    for (var i = 0; i < object.rules.length; i++) {
      final value = object.rules[i];
      bytesCount += TaxRuleSchema.estimateSize(value, offsets, allOffsets);
    }
  }
  bytesCount += 3 + object.series.length * 3;
  bytesCount += 3 + object.strn.length * 3;
  bytesCount += 3 + object.uid.length * 3;
  return bytesCount;
}

void _taxConfigSerialize(
  TaxConfig object,
  IsarWriter writer,
  List<int> offsets,
  Map<Type, List<int>> allOffsets,
) {
  writer.writeString(offsets[0], object.branchId);
  writer.writeBool(offsets[1], object.enabled);
  writer.writeString(offsets[2], object.mode?.name);
  writer.writeLong(offsets[3], object.nextNumber);
  writer.writeObjectList<TaxRule>(
    offsets[4],
    allOffsets,
    TaxRuleSchema.serialize,
    object.rules,
  );
  writer.writeString(offsets[5], object.series);
  writer.writeString(offsets[6], object.strn);
  writer.writeString(offsets[7], object.uid);
}

TaxConfig _taxConfigDeserialize(
  Id id,
  IsarReader reader,
  List<int> offsets,
  Map<Type, List<int>> allOffsets,
) {
  final object = TaxConfig();
  object.branchId = reader.readString(offsets[0]);
  object.enabled = reader.readBool(offsets[1]);
  object.id = id;
  object.mode = _TaxConfigmodeValueEnumMap[reader.readStringOrNull(offsets[2])];
  object.nextNumber = reader.readLong(offsets[3]);
  object.rules = reader.readObjectList<TaxRule>(
        offsets[4],
        TaxRuleSchema.deserialize,
        allOffsets,
        TaxRule(),
      ) ??
      [];
  object.series = reader.readString(offsets[5]);
  object.strn = reader.readString(offsets[6]);
  object.uid = reader.readString(offsets[7]);
  return object;
}

P _taxConfigDeserializeProp<P>(
  IsarReader reader,
  int propertyId,
  int offset,
  Map<Type, List<int>> allOffsets,
) {
  switch (propertyId) {
    case 0:
      return (reader.readString(offset)) as P;
    case 1:
      return (reader.readBool(offset)) as P;
    case 2:
      return (_TaxConfigmodeValueEnumMap[reader.readStringOrNull(offset)]) as P;
    case 3:
      return (reader.readLong(offset)) as P;
    case 4:
      return (reader.readObjectList<TaxRule>(
            offset,
            TaxRuleSchema.deserialize,
            allOffsets,
            TaxRule(),
          ) ??
          []) as P;
    case 5:
      return (reader.readString(offset)) as P;
    case 6:
      return (reader.readString(offset)) as P;
    case 7:
      return (reader.readString(offset)) as P;
    default:
      throw IsarError('Unknown property with id $propertyId');
  }
}

const _TaxConfigmodeEnumValueMap = {
  r'addOn': r'addOn',
  r'included': r'included',
};
const _TaxConfigmodeValueEnumMap = {
  r'addOn': TaxPriceMode.addOn,
  r'included': TaxPriceMode.included,
};

Id _taxConfigGetId(TaxConfig object) {
  return object.id;
}

List<IsarLinkBase<dynamic>> _taxConfigGetLinks(TaxConfig object) {
  return [];
}

void _taxConfigAttach(IsarCollection<dynamic> col, Id id, TaxConfig object) {
  object.id = id;
}

extension TaxConfigQueryWhereSort
    on QueryBuilder<TaxConfig, TaxConfig, QWhere> {
  QueryBuilder<TaxConfig, TaxConfig, QAfterWhere> anyId() {
    return QueryBuilder.apply(this, (query) {
      return query.addWhereClause(const IdWhereClause.any());
    });
  }
}

extension TaxConfigQueryWhere
    on QueryBuilder<TaxConfig, TaxConfig, QWhereClause> {
  QueryBuilder<TaxConfig, TaxConfig, QAfterWhereClause> idEqualTo(Id id) {
    return QueryBuilder.apply(this, (query) {
      return query.addWhereClause(IdWhereClause.between(
        lower: id,
        upper: id,
      ));
    });
  }

  QueryBuilder<TaxConfig, TaxConfig, QAfterWhereClause> idNotEqualTo(Id id) {
    return QueryBuilder.apply(this, (query) {
      if (query.whereSort == Sort.asc) {
        return query
            .addWhereClause(
              IdWhereClause.lessThan(upper: id, includeUpper: false),
            )
            .addWhereClause(
              IdWhereClause.greaterThan(lower: id, includeLower: false),
            );
      } else {
        return query
            .addWhereClause(
              IdWhereClause.greaterThan(lower: id, includeLower: false),
            )
            .addWhereClause(
              IdWhereClause.lessThan(upper: id, includeUpper: false),
            );
      }
    });
  }

  QueryBuilder<TaxConfig, TaxConfig, QAfterWhereClause> idGreaterThan(Id id,
      {bool include = false}) {
    return QueryBuilder.apply(this, (query) {
      return query.addWhereClause(
        IdWhereClause.greaterThan(lower: id, includeLower: include),
      );
    });
  }

  QueryBuilder<TaxConfig, TaxConfig, QAfterWhereClause> idLessThan(Id id,
      {bool include = false}) {
    return QueryBuilder.apply(this, (query) {
      return query.addWhereClause(
        IdWhereClause.lessThan(upper: id, includeUpper: include),
      );
    });
  }

  QueryBuilder<TaxConfig, TaxConfig, QAfterWhereClause> idBetween(
    Id lowerId,
    Id upperId, {
    bool includeLower = true,
    bool includeUpper = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addWhereClause(IdWhereClause.between(
        lower: lowerId,
        includeLower: includeLower,
        upper: upperId,
        includeUpper: includeUpper,
      ));
    });
  }

  QueryBuilder<TaxConfig, TaxConfig, QAfterWhereClause> uidEqualTo(String uid) {
    return QueryBuilder.apply(this, (query) {
      return query.addWhereClause(IndexWhereClause.equalTo(
        indexName: r'uid',
        value: [uid],
      ));
    });
  }

  QueryBuilder<TaxConfig, TaxConfig, QAfterWhereClause> uidNotEqualTo(
      String uid) {
    return QueryBuilder.apply(this, (query) {
      if (query.whereSort == Sort.asc) {
        return query
            .addWhereClause(IndexWhereClause.between(
              indexName: r'uid',
              lower: [],
              upper: [uid],
              includeUpper: false,
            ))
            .addWhereClause(IndexWhereClause.between(
              indexName: r'uid',
              lower: [uid],
              includeLower: false,
              upper: [],
            ));
      } else {
        return query
            .addWhereClause(IndexWhereClause.between(
              indexName: r'uid',
              lower: [uid],
              includeLower: false,
              upper: [],
            ))
            .addWhereClause(IndexWhereClause.between(
              indexName: r'uid',
              lower: [],
              upper: [uid],
              includeUpper: false,
            ));
      }
    });
  }
}

extension TaxConfigQueryFilter
    on QueryBuilder<TaxConfig, TaxConfig, QFilterCondition> {
  QueryBuilder<TaxConfig, TaxConfig, QAfterFilterCondition> branchIdEqualTo(
    String value, {
    bool caseSensitive = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.equalTo(
        property: r'branchId',
        value: value,
        caseSensitive: caseSensitive,
      ));
    });
  }

  QueryBuilder<TaxConfig, TaxConfig, QAfterFilterCondition> branchIdGreaterThan(
    String value, {
    bool include = false,
    bool caseSensitive = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.greaterThan(
        include: include,
        property: r'branchId',
        value: value,
        caseSensitive: caseSensitive,
      ));
    });
  }

  QueryBuilder<TaxConfig, TaxConfig, QAfterFilterCondition> branchIdLessThan(
    String value, {
    bool include = false,
    bool caseSensitive = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.lessThan(
        include: include,
        property: r'branchId',
        value: value,
        caseSensitive: caseSensitive,
      ));
    });
  }

  QueryBuilder<TaxConfig, TaxConfig, QAfterFilterCondition> branchIdBetween(
    String lower,
    String upper, {
    bool includeLower = true,
    bool includeUpper = true,
    bool caseSensitive = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.between(
        property: r'branchId',
        lower: lower,
        includeLower: includeLower,
        upper: upper,
        includeUpper: includeUpper,
        caseSensitive: caseSensitive,
      ));
    });
  }

  QueryBuilder<TaxConfig, TaxConfig, QAfterFilterCondition> branchIdStartsWith(
    String value, {
    bool caseSensitive = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.startsWith(
        property: r'branchId',
        value: value,
        caseSensitive: caseSensitive,
      ));
    });
  }

  QueryBuilder<TaxConfig, TaxConfig, QAfterFilterCondition> branchIdEndsWith(
    String value, {
    bool caseSensitive = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.endsWith(
        property: r'branchId',
        value: value,
        caseSensitive: caseSensitive,
      ));
    });
  }

  QueryBuilder<TaxConfig, TaxConfig, QAfterFilterCondition> branchIdContains(
      String value,
      {bool caseSensitive = true}) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.contains(
        property: r'branchId',
        value: value,
        caseSensitive: caseSensitive,
      ));
    });
  }

  QueryBuilder<TaxConfig, TaxConfig, QAfterFilterCondition> branchIdMatches(
      String pattern,
      {bool caseSensitive = true}) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.matches(
        property: r'branchId',
        wildcard: pattern,
        caseSensitive: caseSensitive,
      ));
    });
  }

  QueryBuilder<TaxConfig, TaxConfig, QAfterFilterCondition> branchIdIsEmpty() {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.equalTo(
        property: r'branchId',
        value: '',
      ));
    });
  }

  QueryBuilder<TaxConfig, TaxConfig, QAfterFilterCondition>
      branchIdIsNotEmpty() {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.greaterThan(
        property: r'branchId',
        value: '',
      ));
    });
  }

  QueryBuilder<TaxConfig, TaxConfig, QAfterFilterCondition> enabledEqualTo(
      bool value) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.equalTo(
        property: r'enabled',
        value: value,
      ));
    });
  }

  QueryBuilder<TaxConfig, TaxConfig, QAfterFilterCondition> idEqualTo(
      Id value) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.equalTo(
        property: r'id',
        value: value,
      ));
    });
  }

  QueryBuilder<TaxConfig, TaxConfig, QAfterFilterCondition> idGreaterThan(
    Id value, {
    bool include = false,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.greaterThan(
        include: include,
        property: r'id',
        value: value,
      ));
    });
  }

  QueryBuilder<TaxConfig, TaxConfig, QAfterFilterCondition> idLessThan(
    Id value, {
    bool include = false,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.lessThan(
        include: include,
        property: r'id',
        value: value,
      ));
    });
  }

  QueryBuilder<TaxConfig, TaxConfig, QAfterFilterCondition> idBetween(
    Id lower,
    Id upper, {
    bool includeLower = true,
    bool includeUpper = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.between(
        property: r'id',
        lower: lower,
        includeLower: includeLower,
        upper: upper,
        includeUpper: includeUpper,
      ));
    });
  }

  QueryBuilder<TaxConfig, TaxConfig, QAfterFilterCondition> modeIsNull() {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(const FilterCondition.isNull(
        property: r'mode',
      ));
    });
  }

  QueryBuilder<TaxConfig, TaxConfig, QAfterFilterCondition> modeIsNotNull() {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(const FilterCondition.isNotNull(
        property: r'mode',
      ));
    });
  }

  QueryBuilder<TaxConfig, TaxConfig, QAfterFilterCondition> modeEqualTo(
    TaxPriceMode? value, {
    bool caseSensitive = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.equalTo(
        property: r'mode',
        value: value,
        caseSensitive: caseSensitive,
      ));
    });
  }

  QueryBuilder<TaxConfig, TaxConfig, QAfterFilterCondition> modeGreaterThan(
    TaxPriceMode? value, {
    bool include = false,
    bool caseSensitive = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.greaterThan(
        include: include,
        property: r'mode',
        value: value,
        caseSensitive: caseSensitive,
      ));
    });
  }

  QueryBuilder<TaxConfig, TaxConfig, QAfterFilterCondition> modeLessThan(
    TaxPriceMode? value, {
    bool include = false,
    bool caseSensitive = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.lessThan(
        include: include,
        property: r'mode',
        value: value,
        caseSensitive: caseSensitive,
      ));
    });
  }

  QueryBuilder<TaxConfig, TaxConfig, QAfterFilterCondition> modeBetween(
    TaxPriceMode? lower,
    TaxPriceMode? upper, {
    bool includeLower = true,
    bool includeUpper = true,
    bool caseSensitive = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.between(
        property: r'mode',
        lower: lower,
        includeLower: includeLower,
        upper: upper,
        includeUpper: includeUpper,
        caseSensitive: caseSensitive,
      ));
    });
  }

  QueryBuilder<TaxConfig, TaxConfig, QAfterFilterCondition> modeStartsWith(
    String value, {
    bool caseSensitive = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.startsWith(
        property: r'mode',
        value: value,
        caseSensitive: caseSensitive,
      ));
    });
  }

  QueryBuilder<TaxConfig, TaxConfig, QAfterFilterCondition> modeEndsWith(
    String value, {
    bool caseSensitive = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.endsWith(
        property: r'mode',
        value: value,
        caseSensitive: caseSensitive,
      ));
    });
  }

  QueryBuilder<TaxConfig, TaxConfig, QAfterFilterCondition> modeContains(
      String value,
      {bool caseSensitive = true}) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.contains(
        property: r'mode',
        value: value,
        caseSensitive: caseSensitive,
      ));
    });
  }

  QueryBuilder<TaxConfig, TaxConfig, QAfterFilterCondition> modeMatches(
      String pattern,
      {bool caseSensitive = true}) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.matches(
        property: r'mode',
        wildcard: pattern,
        caseSensitive: caseSensitive,
      ));
    });
  }

  QueryBuilder<TaxConfig, TaxConfig, QAfterFilterCondition> modeIsEmpty() {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.equalTo(
        property: r'mode',
        value: '',
      ));
    });
  }

  QueryBuilder<TaxConfig, TaxConfig, QAfterFilterCondition> modeIsNotEmpty() {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.greaterThan(
        property: r'mode',
        value: '',
      ));
    });
  }

  QueryBuilder<TaxConfig, TaxConfig, QAfterFilterCondition> nextNumberEqualTo(
      int value) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.equalTo(
        property: r'nextNumber',
        value: value,
      ));
    });
  }

  QueryBuilder<TaxConfig, TaxConfig, QAfterFilterCondition>
      nextNumberGreaterThan(
    int value, {
    bool include = false,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.greaterThan(
        include: include,
        property: r'nextNumber',
        value: value,
      ));
    });
  }

  QueryBuilder<TaxConfig, TaxConfig, QAfterFilterCondition> nextNumberLessThan(
    int value, {
    bool include = false,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.lessThan(
        include: include,
        property: r'nextNumber',
        value: value,
      ));
    });
  }

  QueryBuilder<TaxConfig, TaxConfig, QAfterFilterCondition> nextNumberBetween(
    int lower,
    int upper, {
    bool includeLower = true,
    bool includeUpper = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.between(
        property: r'nextNumber',
        lower: lower,
        includeLower: includeLower,
        upper: upper,
        includeUpper: includeUpper,
      ));
    });
  }

  QueryBuilder<TaxConfig, TaxConfig, QAfterFilterCondition> rulesLengthEqualTo(
      int length) {
    return QueryBuilder.apply(this, (query) {
      return query.listLength(
        r'rules',
        length,
        true,
        length,
        true,
      );
    });
  }

  QueryBuilder<TaxConfig, TaxConfig, QAfterFilterCondition> rulesIsEmpty() {
    return QueryBuilder.apply(this, (query) {
      return query.listLength(
        r'rules',
        0,
        true,
        0,
        true,
      );
    });
  }

  QueryBuilder<TaxConfig, TaxConfig, QAfterFilterCondition> rulesIsNotEmpty() {
    return QueryBuilder.apply(this, (query) {
      return query.listLength(
        r'rules',
        0,
        false,
        999999,
        true,
      );
    });
  }

  QueryBuilder<TaxConfig, TaxConfig, QAfterFilterCondition> rulesLengthLessThan(
    int length, {
    bool include = false,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.listLength(
        r'rules',
        0,
        true,
        length,
        include,
      );
    });
  }

  QueryBuilder<TaxConfig, TaxConfig, QAfterFilterCondition>
      rulesLengthGreaterThan(
    int length, {
    bool include = false,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.listLength(
        r'rules',
        length,
        include,
        999999,
        true,
      );
    });
  }

  QueryBuilder<TaxConfig, TaxConfig, QAfterFilterCondition> rulesLengthBetween(
    int lower,
    int upper, {
    bool includeLower = true,
    bool includeUpper = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.listLength(
        r'rules',
        lower,
        includeLower,
        upper,
        includeUpper,
      );
    });
  }

  QueryBuilder<TaxConfig, TaxConfig, QAfterFilterCondition> seriesEqualTo(
    String value, {
    bool caseSensitive = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.equalTo(
        property: r'series',
        value: value,
        caseSensitive: caseSensitive,
      ));
    });
  }

  QueryBuilder<TaxConfig, TaxConfig, QAfterFilterCondition> seriesGreaterThan(
    String value, {
    bool include = false,
    bool caseSensitive = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.greaterThan(
        include: include,
        property: r'series',
        value: value,
        caseSensitive: caseSensitive,
      ));
    });
  }

  QueryBuilder<TaxConfig, TaxConfig, QAfterFilterCondition> seriesLessThan(
    String value, {
    bool include = false,
    bool caseSensitive = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.lessThan(
        include: include,
        property: r'series',
        value: value,
        caseSensitive: caseSensitive,
      ));
    });
  }

  QueryBuilder<TaxConfig, TaxConfig, QAfterFilterCondition> seriesBetween(
    String lower,
    String upper, {
    bool includeLower = true,
    bool includeUpper = true,
    bool caseSensitive = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.between(
        property: r'series',
        lower: lower,
        includeLower: includeLower,
        upper: upper,
        includeUpper: includeUpper,
        caseSensitive: caseSensitive,
      ));
    });
  }

  QueryBuilder<TaxConfig, TaxConfig, QAfterFilterCondition> seriesStartsWith(
    String value, {
    bool caseSensitive = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.startsWith(
        property: r'series',
        value: value,
        caseSensitive: caseSensitive,
      ));
    });
  }

  QueryBuilder<TaxConfig, TaxConfig, QAfterFilterCondition> seriesEndsWith(
    String value, {
    bool caseSensitive = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.endsWith(
        property: r'series',
        value: value,
        caseSensitive: caseSensitive,
      ));
    });
  }

  QueryBuilder<TaxConfig, TaxConfig, QAfterFilterCondition> seriesContains(
      String value,
      {bool caseSensitive = true}) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.contains(
        property: r'series',
        value: value,
        caseSensitive: caseSensitive,
      ));
    });
  }

  QueryBuilder<TaxConfig, TaxConfig, QAfterFilterCondition> seriesMatches(
      String pattern,
      {bool caseSensitive = true}) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.matches(
        property: r'series',
        wildcard: pattern,
        caseSensitive: caseSensitive,
      ));
    });
  }

  QueryBuilder<TaxConfig, TaxConfig, QAfterFilterCondition> seriesIsEmpty() {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.equalTo(
        property: r'series',
        value: '',
      ));
    });
  }

  QueryBuilder<TaxConfig, TaxConfig, QAfterFilterCondition> seriesIsNotEmpty() {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.greaterThan(
        property: r'series',
        value: '',
      ));
    });
  }

  QueryBuilder<TaxConfig, TaxConfig, QAfterFilterCondition> strnEqualTo(
    String value, {
    bool caseSensitive = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.equalTo(
        property: r'strn',
        value: value,
        caseSensitive: caseSensitive,
      ));
    });
  }

  QueryBuilder<TaxConfig, TaxConfig, QAfterFilterCondition> strnGreaterThan(
    String value, {
    bool include = false,
    bool caseSensitive = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.greaterThan(
        include: include,
        property: r'strn',
        value: value,
        caseSensitive: caseSensitive,
      ));
    });
  }

  QueryBuilder<TaxConfig, TaxConfig, QAfterFilterCondition> strnLessThan(
    String value, {
    bool include = false,
    bool caseSensitive = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.lessThan(
        include: include,
        property: r'strn',
        value: value,
        caseSensitive: caseSensitive,
      ));
    });
  }

  QueryBuilder<TaxConfig, TaxConfig, QAfterFilterCondition> strnBetween(
    String lower,
    String upper, {
    bool includeLower = true,
    bool includeUpper = true,
    bool caseSensitive = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.between(
        property: r'strn',
        lower: lower,
        includeLower: includeLower,
        upper: upper,
        includeUpper: includeUpper,
        caseSensitive: caseSensitive,
      ));
    });
  }

  QueryBuilder<TaxConfig, TaxConfig, QAfterFilterCondition> strnStartsWith(
    String value, {
    bool caseSensitive = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.startsWith(
        property: r'strn',
        value: value,
        caseSensitive: caseSensitive,
      ));
    });
  }

  QueryBuilder<TaxConfig, TaxConfig, QAfterFilterCondition> strnEndsWith(
    String value, {
    bool caseSensitive = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.endsWith(
        property: r'strn',
        value: value,
        caseSensitive: caseSensitive,
      ));
    });
  }

  QueryBuilder<TaxConfig, TaxConfig, QAfterFilterCondition> strnContains(
      String value,
      {bool caseSensitive = true}) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.contains(
        property: r'strn',
        value: value,
        caseSensitive: caseSensitive,
      ));
    });
  }

  QueryBuilder<TaxConfig, TaxConfig, QAfterFilterCondition> strnMatches(
      String pattern,
      {bool caseSensitive = true}) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.matches(
        property: r'strn',
        wildcard: pattern,
        caseSensitive: caseSensitive,
      ));
    });
  }

  QueryBuilder<TaxConfig, TaxConfig, QAfterFilterCondition> strnIsEmpty() {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.equalTo(
        property: r'strn',
        value: '',
      ));
    });
  }

  QueryBuilder<TaxConfig, TaxConfig, QAfterFilterCondition> strnIsNotEmpty() {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.greaterThan(
        property: r'strn',
        value: '',
      ));
    });
  }

  QueryBuilder<TaxConfig, TaxConfig, QAfterFilterCondition> uidEqualTo(
    String value, {
    bool caseSensitive = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.equalTo(
        property: r'uid',
        value: value,
        caseSensitive: caseSensitive,
      ));
    });
  }

  QueryBuilder<TaxConfig, TaxConfig, QAfterFilterCondition> uidGreaterThan(
    String value, {
    bool include = false,
    bool caseSensitive = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.greaterThan(
        include: include,
        property: r'uid',
        value: value,
        caseSensitive: caseSensitive,
      ));
    });
  }

  QueryBuilder<TaxConfig, TaxConfig, QAfterFilterCondition> uidLessThan(
    String value, {
    bool include = false,
    bool caseSensitive = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.lessThan(
        include: include,
        property: r'uid',
        value: value,
        caseSensitive: caseSensitive,
      ));
    });
  }

  QueryBuilder<TaxConfig, TaxConfig, QAfterFilterCondition> uidBetween(
    String lower,
    String upper, {
    bool includeLower = true,
    bool includeUpper = true,
    bool caseSensitive = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.between(
        property: r'uid',
        lower: lower,
        includeLower: includeLower,
        upper: upper,
        includeUpper: includeUpper,
        caseSensitive: caseSensitive,
      ));
    });
  }

  QueryBuilder<TaxConfig, TaxConfig, QAfterFilterCondition> uidStartsWith(
    String value, {
    bool caseSensitive = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.startsWith(
        property: r'uid',
        value: value,
        caseSensitive: caseSensitive,
      ));
    });
  }

  QueryBuilder<TaxConfig, TaxConfig, QAfterFilterCondition> uidEndsWith(
    String value, {
    bool caseSensitive = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.endsWith(
        property: r'uid',
        value: value,
        caseSensitive: caseSensitive,
      ));
    });
  }

  QueryBuilder<TaxConfig, TaxConfig, QAfterFilterCondition> uidContains(
      String value,
      {bool caseSensitive = true}) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.contains(
        property: r'uid',
        value: value,
        caseSensitive: caseSensitive,
      ));
    });
  }

  QueryBuilder<TaxConfig, TaxConfig, QAfterFilterCondition> uidMatches(
      String pattern,
      {bool caseSensitive = true}) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.matches(
        property: r'uid',
        wildcard: pattern,
        caseSensitive: caseSensitive,
      ));
    });
  }

  QueryBuilder<TaxConfig, TaxConfig, QAfterFilterCondition> uidIsEmpty() {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.equalTo(
        property: r'uid',
        value: '',
      ));
    });
  }

  QueryBuilder<TaxConfig, TaxConfig, QAfterFilterCondition> uidIsNotEmpty() {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.greaterThan(
        property: r'uid',
        value: '',
      ));
    });
  }
}

extension TaxConfigQueryObject
    on QueryBuilder<TaxConfig, TaxConfig, QFilterCondition> {
  QueryBuilder<TaxConfig, TaxConfig, QAfterFilterCondition> rulesElement(
      FilterQuery<TaxRule> q) {
    return QueryBuilder.apply(this, (query) {
      return query.object(q, r'rules');
    });
  }
}

extension TaxConfigQueryLinks
    on QueryBuilder<TaxConfig, TaxConfig, QFilterCondition> {}

extension TaxConfigQuerySortBy on QueryBuilder<TaxConfig, TaxConfig, QSortBy> {
  QueryBuilder<TaxConfig, TaxConfig, QAfterSortBy> sortByBranchId() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'branchId', Sort.asc);
    });
  }

  QueryBuilder<TaxConfig, TaxConfig, QAfterSortBy> sortByBranchIdDesc() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'branchId', Sort.desc);
    });
  }

  QueryBuilder<TaxConfig, TaxConfig, QAfterSortBy> sortByEnabled() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'enabled', Sort.asc);
    });
  }

  QueryBuilder<TaxConfig, TaxConfig, QAfterSortBy> sortByEnabledDesc() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'enabled', Sort.desc);
    });
  }

  QueryBuilder<TaxConfig, TaxConfig, QAfterSortBy> sortByMode() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'mode', Sort.asc);
    });
  }

  QueryBuilder<TaxConfig, TaxConfig, QAfterSortBy> sortByModeDesc() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'mode', Sort.desc);
    });
  }

  QueryBuilder<TaxConfig, TaxConfig, QAfterSortBy> sortByNextNumber() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'nextNumber', Sort.asc);
    });
  }

  QueryBuilder<TaxConfig, TaxConfig, QAfterSortBy> sortByNextNumberDesc() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'nextNumber', Sort.desc);
    });
  }

  QueryBuilder<TaxConfig, TaxConfig, QAfterSortBy> sortBySeries() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'series', Sort.asc);
    });
  }

  QueryBuilder<TaxConfig, TaxConfig, QAfterSortBy> sortBySeriesDesc() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'series', Sort.desc);
    });
  }

  QueryBuilder<TaxConfig, TaxConfig, QAfterSortBy> sortByStrn() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'strn', Sort.asc);
    });
  }

  QueryBuilder<TaxConfig, TaxConfig, QAfterSortBy> sortByStrnDesc() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'strn', Sort.desc);
    });
  }

  QueryBuilder<TaxConfig, TaxConfig, QAfterSortBy> sortByUid() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'uid', Sort.asc);
    });
  }

  QueryBuilder<TaxConfig, TaxConfig, QAfterSortBy> sortByUidDesc() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'uid', Sort.desc);
    });
  }
}

extension TaxConfigQuerySortThenBy
    on QueryBuilder<TaxConfig, TaxConfig, QSortThenBy> {
  QueryBuilder<TaxConfig, TaxConfig, QAfterSortBy> thenByBranchId() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'branchId', Sort.asc);
    });
  }

  QueryBuilder<TaxConfig, TaxConfig, QAfterSortBy> thenByBranchIdDesc() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'branchId', Sort.desc);
    });
  }

  QueryBuilder<TaxConfig, TaxConfig, QAfterSortBy> thenByEnabled() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'enabled', Sort.asc);
    });
  }

  QueryBuilder<TaxConfig, TaxConfig, QAfterSortBy> thenByEnabledDesc() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'enabled', Sort.desc);
    });
  }

  QueryBuilder<TaxConfig, TaxConfig, QAfterSortBy> thenById() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'id', Sort.asc);
    });
  }

  QueryBuilder<TaxConfig, TaxConfig, QAfterSortBy> thenByIdDesc() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'id', Sort.desc);
    });
  }

  QueryBuilder<TaxConfig, TaxConfig, QAfterSortBy> thenByMode() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'mode', Sort.asc);
    });
  }

  QueryBuilder<TaxConfig, TaxConfig, QAfterSortBy> thenByModeDesc() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'mode', Sort.desc);
    });
  }

  QueryBuilder<TaxConfig, TaxConfig, QAfterSortBy> thenByNextNumber() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'nextNumber', Sort.asc);
    });
  }

  QueryBuilder<TaxConfig, TaxConfig, QAfterSortBy> thenByNextNumberDesc() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'nextNumber', Sort.desc);
    });
  }

  QueryBuilder<TaxConfig, TaxConfig, QAfterSortBy> thenBySeries() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'series', Sort.asc);
    });
  }

  QueryBuilder<TaxConfig, TaxConfig, QAfterSortBy> thenBySeriesDesc() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'series', Sort.desc);
    });
  }

  QueryBuilder<TaxConfig, TaxConfig, QAfterSortBy> thenByStrn() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'strn', Sort.asc);
    });
  }

  QueryBuilder<TaxConfig, TaxConfig, QAfterSortBy> thenByStrnDesc() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'strn', Sort.desc);
    });
  }

  QueryBuilder<TaxConfig, TaxConfig, QAfterSortBy> thenByUid() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'uid', Sort.asc);
    });
  }

  QueryBuilder<TaxConfig, TaxConfig, QAfterSortBy> thenByUidDesc() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'uid', Sort.desc);
    });
  }
}

extension TaxConfigQueryWhereDistinct
    on QueryBuilder<TaxConfig, TaxConfig, QDistinct> {
  QueryBuilder<TaxConfig, TaxConfig, QDistinct> distinctByBranchId(
      {bool caseSensitive = true}) {
    return QueryBuilder.apply(this, (query) {
      return query.addDistinctBy(r'branchId', caseSensitive: caseSensitive);
    });
  }

  QueryBuilder<TaxConfig, TaxConfig, QDistinct> distinctByEnabled() {
    return QueryBuilder.apply(this, (query) {
      return query.addDistinctBy(r'enabled');
    });
  }

  QueryBuilder<TaxConfig, TaxConfig, QDistinct> distinctByMode(
      {bool caseSensitive = true}) {
    return QueryBuilder.apply(this, (query) {
      return query.addDistinctBy(r'mode', caseSensitive: caseSensitive);
    });
  }

  QueryBuilder<TaxConfig, TaxConfig, QDistinct> distinctByNextNumber() {
    return QueryBuilder.apply(this, (query) {
      return query.addDistinctBy(r'nextNumber');
    });
  }

  QueryBuilder<TaxConfig, TaxConfig, QDistinct> distinctBySeries(
      {bool caseSensitive = true}) {
    return QueryBuilder.apply(this, (query) {
      return query.addDistinctBy(r'series', caseSensitive: caseSensitive);
    });
  }

  QueryBuilder<TaxConfig, TaxConfig, QDistinct> distinctByStrn(
      {bool caseSensitive = true}) {
    return QueryBuilder.apply(this, (query) {
      return query.addDistinctBy(r'strn', caseSensitive: caseSensitive);
    });
  }

  QueryBuilder<TaxConfig, TaxConfig, QDistinct> distinctByUid(
      {bool caseSensitive = true}) {
    return QueryBuilder.apply(this, (query) {
      return query.addDistinctBy(r'uid', caseSensitive: caseSensitive);
    });
  }
}

extension TaxConfigQueryProperty
    on QueryBuilder<TaxConfig, TaxConfig, QQueryProperty> {
  QueryBuilder<TaxConfig, int, QQueryOperations> idProperty() {
    return QueryBuilder.apply(this, (query) {
      return query.addPropertyName(r'id');
    });
  }

  QueryBuilder<TaxConfig, String, QQueryOperations> branchIdProperty() {
    return QueryBuilder.apply(this, (query) {
      return query.addPropertyName(r'branchId');
    });
  }

  QueryBuilder<TaxConfig, bool, QQueryOperations> enabledProperty() {
    return QueryBuilder.apply(this, (query) {
      return query.addPropertyName(r'enabled');
    });
  }

  QueryBuilder<TaxConfig, TaxPriceMode?, QQueryOperations> modeProperty() {
    return QueryBuilder.apply(this, (query) {
      return query.addPropertyName(r'mode');
    });
  }

  QueryBuilder<TaxConfig, int, QQueryOperations> nextNumberProperty() {
    return QueryBuilder.apply(this, (query) {
      return query.addPropertyName(r'nextNumber');
    });
  }

  QueryBuilder<TaxConfig, List<TaxRule>, QQueryOperations> rulesProperty() {
    return QueryBuilder.apply(this, (query) {
      return query.addPropertyName(r'rules');
    });
  }

  QueryBuilder<TaxConfig, String, QQueryOperations> seriesProperty() {
    return QueryBuilder.apply(this, (query) {
      return query.addPropertyName(r'series');
    });
  }

  QueryBuilder<TaxConfig, String, QQueryOperations> strnProperty() {
    return QueryBuilder.apply(this, (query) {
      return query.addPropertyName(r'strn');
    });
  }

  QueryBuilder<TaxConfig, String, QQueryOperations> uidProperty() {
    return QueryBuilder.apply(this, (query) {
      return query.addPropertyName(r'uid');
    });
  }
}

// coverage:ignore-file
// ignore_for_file: duplicate_ignore, non_constant_identifier_names, constant_identifier_names, invalid_use_of_protected_member, unnecessary_cast, prefer_const_constructors, lines_longer_than_80_chars, require_trailing_commas, inference_failure_on_function_invocation, unnecessary_parenthesis, unnecessary_raw_strings, unnecessary_null_checks, join_return_with_assignment, prefer_final_locals, avoid_js_rounded_ints, avoid_positional_boolean_parameters, always_specify_types, experimental_member_use

extension GetSaleTaxRecordCollection on Isar {
  IsarCollection<SaleTaxRecord> get saleTaxRecords => this.collection();
}

const SaleTaxRecordSchema = CollectionSchema(
  name: r'SaleTaxRecord',
  id: -6665367716193322273,
  properties: {
    r'bike': PropertySchema(
      id: 0,
      name: r'bike',
      type: IsarType.string,
    ),
    r'branchId': PropertySchema(
      id: 1,
      name: r'branchId',
      type: IsarType.string,
    ),
    r'cancellationReason': PropertySchema(
      id: 2,
      name: r'cancellationReason',
      type: IsarType.string,
    ),
    r'cancelledAt': PropertySchema(
      id: 3,
      name: r'cancelledAt',
      type: IsarType.dateTime,
    ),
    r'cancelledBy': PropertySchema(
      id: 4,
      name: r'cancelledBy',
      type: IsarType.string,
    ),
    r'customer': PropertySchema(
      id: 5,
      name: r'customer',
      type: IsarType.string,
    ),
    r'grossPaisa': PropertySchema(
      id: 6,
      name: r'grossPaisa',
      type: IsarType.long,
    ),
    r'installment': PropertySchema(
      id: 7,
      name: r'installment',
      type: IsarType.bool,
    ),
    r'issuedAt': PropertySchema(
      id: 8,
      name: r'issuedAt',
      type: IsarType.dateTime,
    ),
    r'lines': PropertySchema(
      id: 9,
      name: r'lines',
      type: IsarType.objectList,
      target: r'SaleTaxLine',
    ),
    r'netPaisa': PropertySchema(
      id: 10,
      name: r'netPaisa',
      type: IsarType.long,
    ),
    r'originalMonthlyPaisa': PropertySchema(
      id: 11,
      name: r'originalMonthlyPaisa',
      type: IsarType.long,
    ),
    r'originalMonths': PropertySchema(
      id: 12,
      name: r'originalMonths',
      type: IsarType.long,
    ),
    r'priceMode': PropertySchema(
      id: 13,
      name: r'priceMode',
      type: IsarType.byte,
      enumMap: _SaleTaxRecordpriceModeEnumValueMap,
    ),
    r'receiptNumber': PropertySchema(
      id: 14,
      name: r'receiptNumber',
      type: IsarType.string,
    ),
    r'saleId': PropertySchema(
      id: 15,
      name: r'saleId',
      type: IsarType.long,
    ),
    r'saleUid': PropertySchema(
      id: 16,
      name: r'saleUid',
      type: IsarType.string,
    ),
    r'strn': PropertySchema(
      id: 17,
      name: r'strn',
      type: IsarType.string,
    ),
    r'taxPaisa': PropertySchema(
      id: 18,
      name: r'taxPaisa',
      type: IsarType.long,
    ),
    r'uid': PropertySchema(
      id: 19,
      name: r'uid',
      type: IsarType.string,
    ),
    r'upfrontPaisa': PropertySchema(
      id: 20,
      name: r'upfrontPaisa',
      type: IsarType.long,
    )
  },
  estimateSize: _saleTaxRecordEstimateSize,
  serialize: _saleTaxRecordSerialize,
  deserialize: _saleTaxRecordDeserialize,
  deserializeProp: _saleTaxRecordDeserializeProp,
  idName: r'id',
  indexes: {
    r'saleId': IndexSchema(
      id: -4056742760800787207,
      name: r'saleId',
      unique: false,
      replace: false,
      properties: [
        IndexPropertySchema(
          name: r'saleId',
          type: IndexType.value,
          caseSensitive: false,
        )
      ],
    ),
    r'receiptNumber': IndexSchema(
      id: 8071966642472722380,
      name: r'receiptNumber',
      unique: true,
      replace: false,
      properties: [
        IndexPropertySchema(
          name: r'receiptNumber',
          type: IndexType.hash,
          caseSensitive: true,
        )
      ],
    ),
    r'uid': IndexSchema(
      id: 8193695471701937315,
      name: r'uid',
      unique: false,
      replace: false,
      properties: [
        IndexPropertySchema(
          name: r'uid',
          type: IndexType.hash,
          caseSensitive: true,
        )
      ],
    )
  },
  links: {},
  embeddedSchemas: {r'SaleTaxLine': SaleTaxLineSchema},
  getId: _saleTaxRecordGetId,
  getLinks: _saleTaxRecordGetLinks,
  attach: _saleTaxRecordAttach,
  version: '3.4.1',
);

int _saleTaxRecordEstimateSize(
  SaleTaxRecord object,
  List<int> offsets,
  Map<Type, List<int>> allOffsets,
) {
  var bytesCount = offsets.last;
  bytesCount += 3 + object.bike.length * 3;
  bytesCount += 3 + object.branchId.length * 3;
  {
    final value = object.cancellationReason;
    if (value != null) {
      bytesCount += 3 + value.length * 3;
    }
  }
  {
    final value = object.cancelledBy;
    if (value != null) {
      bytesCount += 3 + value.length * 3;
    }
  }
  bytesCount += 3 + object.customer.length * 3;
  bytesCount += 3 + object.lines.length * 3;
  {
    final offsets = allOffsets[SaleTaxLine]!;
    for (var i = 0; i < object.lines.length; i++) {
      final value = object.lines[i];
      bytesCount += SaleTaxLineSchema.estimateSize(value, offsets, allOffsets);
    }
  }
  bytesCount += 3 + object.receiptNumber.length * 3;
  bytesCount += 3 + object.saleUid.length * 3;
  bytesCount += 3 + object.strn.length * 3;
  bytesCount += 3 + object.uid.length * 3;
  return bytesCount;
}

void _saleTaxRecordSerialize(
  SaleTaxRecord object,
  IsarWriter writer,
  List<int> offsets,
  Map<Type, List<int>> allOffsets,
) {
  writer.writeString(offsets[0], object.bike);
  writer.writeString(offsets[1], object.branchId);
  writer.writeString(offsets[2], object.cancellationReason);
  writer.writeDateTime(offsets[3], object.cancelledAt);
  writer.writeString(offsets[4], object.cancelledBy);
  writer.writeString(offsets[5], object.customer);
  writer.writeLong(offsets[6], object.grossPaisa);
  writer.writeBool(offsets[7], object.installment);
  writer.writeDateTime(offsets[8], object.issuedAt);
  writer.writeObjectList<SaleTaxLine>(
    offsets[9],
    allOffsets,
    SaleTaxLineSchema.serialize,
    object.lines,
  );
  writer.writeLong(offsets[10], object.netPaisa);
  writer.writeLong(offsets[11], object.originalMonthlyPaisa);
  writer.writeLong(offsets[12], object.originalMonths);
  writer.writeByte(offsets[13], object.priceMode.index);
  writer.writeString(offsets[14], object.receiptNumber);
  writer.writeLong(offsets[15], object.saleId);
  writer.writeString(offsets[16], object.saleUid);
  writer.writeString(offsets[17], object.strn);
  writer.writeLong(offsets[18], object.taxPaisa);
  writer.writeString(offsets[19], object.uid);
  writer.writeLong(offsets[20], object.upfrontPaisa);
}

SaleTaxRecord _saleTaxRecordDeserialize(
  Id id,
  IsarReader reader,
  List<int> offsets,
  Map<Type, List<int>> allOffsets,
) {
  final object = SaleTaxRecord();
  object.bike = reader.readString(offsets[0]);
  object.branchId = reader.readString(offsets[1]);
  object.cancellationReason = reader.readStringOrNull(offsets[2]);
  object.cancelledAt = reader.readDateTimeOrNull(offsets[3]);
  object.cancelledBy = reader.readStringOrNull(offsets[4]);
  object.customer = reader.readString(offsets[5]);
  object.grossPaisa = reader.readLong(offsets[6]);
  object.id = id;
  object.installment = reader.readBool(offsets[7]);
  object.issuedAt = reader.readDateTime(offsets[8]);
  object.lines = reader.readObjectList<SaleTaxLine>(
        offsets[9],
        SaleTaxLineSchema.deserialize,
        allOffsets,
        SaleTaxLine(),
      ) ??
      [];
  object.netPaisa = reader.readLong(offsets[10]);
  object.originalMonthlyPaisa = reader.readLongOrNull(offsets[11]);
  object.originalMonths = reader.readLongOrNull(offsets[12]);
  object.priceMode =
      _SaleTaxRecordpriceModeValueEnumMap[reader.readByteOrNull(offsets[13])] ??
          TaxPriceMode.addOn;
  object.receiptNumber = reader.readString(offsets[14]);
  object.saleId = reader.readLong(offsets[15]);
  object.saleUid = reader.readString(offsets[16]);
  object.strn = reader.readString(offsets[17]);
  object.taxPaisa = reader.readLong(offsets[18]);
  object.uid = reader.readString(offsets[19]);
  object.upfrontPaisa = reader.readLong(offsets[20]);
  return object;
}

P _saleTaxRecordDeserializeProp<P>(
  IsarReader reader,
  int propertyId,
  int offset,
  Map<Type, List<int>> allOffsets,
) {
  switch (propertyId) {
    case 0:
      return (reader.readString(offset)) as P;
    case 1:
      return (reader.readString(offset)) as P;
    case 2:
      return (reader.readStringOrNull(offset)) as P;
    case 3:
      return (reader.readDateTimeOrNull(offset)) as P;
    case 4:
      return (reader.readStringOrNull(offset)) as P;
    case 5:
      return (reader.readString(offset)) as P;
    case 6:
      return (reader.readLong(offset)) as P;
    case 7:
      return (reader.readBool(offset)) as P;
    case 8:
      return (reader.readDateTime(offset)) as P;
    case 9:
      return (reader.readObjectList<SaleTaxLine>(
            offset,
            SaleTaxLineSchema.deserialize,
            allOffsets,
            SaleTaxLine(),
          ) ??
          []) as P;
    case 10:
      return (reader.readLong(offset)) as P;
    case 11:
      return (reader.readLongOrNull(offset)) as P;
    case 12:
      return (reader.readLongOrNull(offset)) as P;
    case 13:
      return (_SaleTaxRecordpriceModeValueEnumMap[
              reader.readByteOrNull(offset)] ??
          TaxPriceMode.addOn) as P;
    case 14:
      return (reader.readString(offset)) as P;
    case 15:
      return (reader.readLong(offset)) as P;
    case 16:
      return (reader.readString(offset)) as P;
    case 17:
      return (reader.readString(offset)) as P;
    case 18:
      return (reader.readLong(offset)) as P;
    case 19:
      return (reader.readString(offset)) as P;
    case 20:
      return (reader.readLong(offset)) as P;
    default:
      throw IsarError('Unknown property with id $propertyId');
  }
}

const _SaleTaxRecordpriceModeEnumValueMap = {
  'addOn': 0,
  'included': 1,
};
const _SaleTaxRecordpriceModeValueEnumMap = {
  0: TaxPriceMode.addOn,
  1: TaxPriceMode.included,
};

Id _saleTaxRecordGetId(SaleTaxRecord object) {
  return object.id;
}

List<IsarLinkBase<dynamic>> _saleTaxRecordGetLinks(SaleTaxRecord object) {
  return [];
}

void _saleTaxRecordAttach(
    IsarCollection<dynamic> col, Id id, SaleTaxRecord object) {
  object.id = id;
}

extension SaleTaxRecordByIndex on IsarCollection<SaleTaxRecord> {
  Future<SaleTaxRecord?> getByReceiptNumber(String receiptNumber) {
    return getByIndex(r'receiptNumber', [receiptNumber]);
  }

  SaleTaxRecord? getByReceiptNumberSync(String receiptNumber) {
    return getByIndexSync(r'receiptNumber', [receiptNumber]);
  }

  Future<bool> deleteByReceiptNumber(String receiptNumber) {
    return deleteByIndex(r'receiptNumber', [receiptNumber]);
  }

  bool deleteByReceiptNumberSync(String receiptNumber) {
    return deleteByIndexSync(r'receiptNumber', [receiptNumber]);
  }

  Future<List<SaleTaxRecord?>> getAllByReceiptNumber(
      List<String> receiptNumberValues) {
    final values = receiptNumberValues.map((e) => [e]).toList();
    return getAllByIndex(r'receiptNumber', values);
  }

  List<SaleTaxRecord?> getAllByReceiptNumberSync(
      List<String> receiptNumberValues) {
    final values = receiptNumberValues.map((e) => [e]).toList();
    return getAllByIndexSync(r'receiptNumber', values);
  }

  Future<int> deleteAllByReceiptNumber(List<String> receiptNumberValues) {
    final values = receiptNumberValues.map((e) => [e]).toList();
    return deleteAllByIndex(r'receiptNumber', values);
  }

  int deleteAllByReceiptNumberSync(List<String> receiptNumberValues) {
    final values = receiptNumberValues.map((e) => [e]).toList();
    return deleteAllByIndexSync(r'receiptNumber', values);
  }

  Future<Id> putByReceiptNumber(SaleTaxRecord object) {
    return putByIndex(r'receiptNumber', object);
  }

  Id putByReceiptNumberSync(SaleTaxRecord object, {bool saveLinks = true}) {
    return putByIndexSync(r'receiptNumber', object, saveLinks: saveLinks);
  }

  Future<List<Id>> putAllByReceiptNumber(List<SaleTaxRecord> objects) {
    return putAllByIndex(r'receiptNumber', objects);
  }

  List<Id> putAllByReceiptNumberSync(List<SaleTaxRecord> objects,
      {bool saveLinks = true}) {
    return putAllByIndexSync(r'receiptNumber', objects, saveLinks: saveLinks);
  }
}

extension SaleTaxRecordQueryWhereSort
    on QueryBuilder<SaleTaxRecord, SaleTaxRecord, QWhere> {
  QueryBuilder<SaleTaxRecord, SaleTaxRecord, QAfterWhere> anyId() {
    return QueryBuilder.apply(this, (query) {
      return query.addWhereClause(const IdWhereClause.any());
    });
  }

  QueryBuilder<SaleTaxRecord, SaleTaxRecord, QAfterWhere> anySaleId() {
    return QueryBuilder.apply(this, (query) {
      return query.addWhereClause(
        const IndexWhereClause.any(indexName: r'saleId'),
      );
    });
  }
}

extension SaleTaxRecordQueryWhere
    on QueryBuilder<SaleTaxRecord, SaleTaxRecord, QWhereClause> {
  QueryBuilder<SaleTaxRecord, SaleTaxRecord, QAfterWhereClause> idEqualTo(
      Id id) {
    return QueryBuilder.apply(this, (query) {
      return query.addWhereClause(IdWhereClause.between(
        lower: id,
        upper: id,
      ));
    });
  }

  QueryBuilder<SaleTaxRecord, SaleTaxRecord, QAfterWhereClause> idNotEqualTo(
      Id id) {
    return QueryBuilder.apply(this, (query) {
      if (query.whereSort == Sort.asc) {
        return query
            .addWhereClause(
              IdWhereClause.lessThan(upper: id, includeUpper: false),
            )
            .addWhereClause(
              IdWhereClause.greaterThan(lower: id, includeLower: false),
            );
      } else {
        return query
            .addWhereClause(
              IdWhereClause.greaterThan(lower: id, includeLower: false),
            )
            .addWhereClause(
              IdWhereClause.lessThan(upper: id, includeUpper: false),
            );
      }
    });
  }

  QueryBuilder<SaleTaxRecord, SaleTaxRecord, QAfterWhereClause> idGreaterThan(
      Id id,
      {bool include = false}) {
    return QueryBuilder.apply(this, (query) {
      return query.addWhereClause(
        IdWhereClause.greaterThan(lower: id, includeLower: include),
      );
    });
  }

  QueryBuilder<SaleTaxRecord, SaleTaxRecord, QAfterWhereClause> idLessThan(
      Id id,
      {bool include = false}) {
    return QueryBuilder.apply(this, (query) {
      return query.addWhereClause(
        IdWhereClause.lessThan(upper: id, includeUpper: include),
      );
    });
  }

  QueryBuilder<SaleTaxRecord, SaleTaxRecord, QAfterWhereClause> idBetween(
    Id lowerId,
    Id upperId, {
    bool includeLower = true,
    bool includeUpper = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addWhereClause(IdWhereClause.between(
        lower: lowerId,
        includeLower: includeLower,
        upper: upperId,
        includeUpper: includeUpper,
      ));
    });
  }

  QueryBuilder<SaleTaxRecord, SaleTaxRecord, QAfterWhereClause> saleIdEqualTo(
      int saleId) {
    return QueryBuilder.apply(this, (query) {
      return query.addWhereClause(IndexWhereClause.equalTo(
        indexName: r'saleId',
        value: [saleId],
      ));
    });
  }

  QueryBuilder<SaleTaxRecord, SaleTaxRecord, QAfterWhereClause>
      saleIdNotEqualTo(int saleId) {
    return QueryBuilder.apply(this, (query) {
      if (query.whereSort == Sort.asc) {
        return query
            .addWhereClause(IndexWhereClause.between(
              indexName: r'saleId',
              lower: [],
              upper: [saleId],
              includeUpper: false,
            ))
            .addWhereClause(IndexWhereClause.between(
              indexName: r'saleId',
              lower: [saleId],
              includeLower: false,
              upper: [],
            ));
      } else {
        return query
            .addWhereClause(IndexWhereClause.between(
              indexName: r'saleId',
              lower: [saleId],
              includeLower: false,
              upper: [],
            ))
            .addWhereClause(IndexWhereClause.between(
              indexName: r'saleId',
              lower: [],
              upper: [saleId],
              includeUpper: false,
            ));
      }
    });
  }

  QueryBuilder<SaleTaxRecord, SaleTaxRecord, QAfterWhereClause>
      saleIdGreaterThan(
    int saleId, {
    bool include = false,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addWhereClause(IndexWhereClause.between(
        indexName: r'saleId',
        lower: [saleId],
        includeLower: include,
        upper: [],
      ));
    });
  }

  QueryBuilder<SaleTaxRecord, SaleTaxRecord, QAfterWhereClause> saleIdLessThan(
    int saleId, {
    bool include = false,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addWhereClause(IndexWhereClause.between(
        indexName: r'saleId',
        lower: [],
        upper: [saleId],
        includeUpper: include,
      ));
    });
  }

  QueryBuilder<SaleTaxRecord, SaleTaxRecord, QAfterWhereClause> saleIdBetween(
    int lowerSaleId,
    int upperSaleId, {
    bool includeLower = true,
    bool includeUpper = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addWhereClause(IndexWhereClause.between(
        indexName: r'saleId',
        lower: [lowerSaleId],
        includeLower: includeLower,
        upper: [upperSaleId],
        includeUpper: includeUpper,
      ));
    });
  }

  QueryBuilder<SaleTaxRecord, SaleTaxRecord, QAfterWhereClause>
      receiptNumberEqualTo(String receiptNumber) {
    return QueryBuilder.apply(this, (query) {
      return query.addWhereClause(IndexWhereClause.equalTo(
        indexName: r'receiptNumber',
        value: [receiptNumber],
      ));
    });
  }

  QueryBuilder<SaleTaxRecord, SaleTaxRecord, QAfterWhereClause>
      receiptNumberNotEqualTo(String receiptNumber) {
    return QueryBuilder.apply(this, (query) {
      if (query.whereSort == Sort.asc) {
        return query
            .addWhereClause(IndexWhereClause.between(
              indexName: r'receiptNumber',
              lower: [],
              upper: [receiptNumber],
              includeUpper: false,
            ))
            .addWhereClause(IndexWhereClause.between(
              indexName: r'receiptNumber',
              lower: [receiptNumber],
              includeLower: false,
              upper: [],
            ));
      } else {
        return query
            .addWhereClause(IndexWhereClause.between(
              indexName: r'receiptNumber',
              lower: [receiptNumber],
              includeLower: false,
              upper: [],
            ))
            .addWhereClause(IndexWhereClause.between(
              indexName: r'receiptNumber',
              lower: [],
              upper: [receiptNumber],
              includeUpper: false,
            ));
      }
    });
  }

  QueryBuilder<SaleTaxRecord, SaleTaxRecord, QAfterWhereClause> uidEqualTo(
      String uid) {
    return QueryBuilder.apply(this, (query) {
      return query.addWhereClause(IndexWhereClause.equalTo(
        indexName: r'uid',
        value: [uid],
      ));
    });
  }

  QueryBuilder<SaleTaxRecord, SaleTaxRecord, QAfterWhereClause> uidNotEqualTo(
      String uid) {
    return QueryBuilder.apply(this, (query) {
      if (query.whereSort == Sort.asc) {
        return query
            .addWhereClause(IndexWhereClause.between(
              indexName: r'uid',
              lower: [],
              upper: [uid],
              includeUpper: false,
            ))
            .addWhereClause(IndexWhereClause.between(
              indexName: r'uid',
              lower: [uid],
              includeLower: false,
              upper: [],
            ));
      } else {
        return query
            .addWhereClause(IndexWhereClause.between(
              indexName: r'uid',
              lower: [uid],
              includeLower: false,
              upper: [],
            ))
            .addWhereClause(IndexWhereClause.between(
              indexName: r'uid',
              lower: [],
              upper: [uid],
              includeUpper: false,
            ));
      }
    });
  }
}

extension SaleTaxRecordQueryFilter
    on QueryBuilder<SaleTaxRecord, SaleTaxRecord, QFilterCondition> {
  QueryBuilder<SaleTaxRecord, SaleTaxRecord, QAfterFilterCondition> bikeEqualTo(
    String value, {
    bool caseSensitive = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.equalTo(
        property: r'bike',
        value: value,
        caseSensitive: caseSensitive,
      ));
    });
  }

  QueryBuilder<SaleTaxRecord, SaleTaxRecord, QAfterFilterCondition>
      bikeGreaterThan(
    String value, {
    bool include = false,
    bool caseSensitive = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.greaterThan(
        include: include,
        property: r'bike',
        value: value,
        caseSensitive: caseSensitive,
      ));
    });
  }

  QueryBuilder<SaleTaxRecord, SaleTaxRecord, QAfterFilterCondition>
      bikeLessThan(
    String value, {
    bool include = false,
    bool caseSensitive = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.lessThan(
        include: include,
        property: r'bike',
        value: value,
        caseSensitive: caseSensitive,
      ));
    });
  }

  QueryBuilder<SaleTaxRecord, SaleTaxRecord, QAfterFilterCondition> bikeBetween(
    String lower,
    String upper, {
    bool includeLower = true,
    bool includeUpper = true,
    bool caseSensitive = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.between(
        property: r'bike',
        lower: lower,
        includeLower: includeLower,
        upper: upper,
        includeUpper: includeUpper,
        caseSensitive: caseSensitive,
      ));
    });
  }

  QueryBuilder<SaleTaxRecord, SaleTaxRecord, QAfterFilterCondition>
      bikeStartsWith(
    String value, {
    bool caseSensitive = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.startsWith(
        property: r'bike',
        value: value,
        caseSensitive: caseSensitive,
      ));
    });
  }

  QueryBuilder<SaleTaxRecord, SaleTaxRecord, QAfterFilterCondition>
      bikeEndsWith(
    String value, {
    bool caseSensitive = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.endsWith(
        property: r'bike',
        value: value,
        caseSensitive: caseSensitive,
      ));
    });
  }

  QueryBuilder<SaleTaxRecord, SaleTaxRecord, QAfterFilterCondition>
      bikeContains(String value, {bool caseSensitive = true}) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.contains(
        property: r'bike',
        value: value,
        caseSensitive: caseSensitive,
      ));
    });
  }

  QueryBuilder<SaleTaxRecord, SaleTaxRecord, QAfterFilterCondition> bikeMatches(
      String pattern,
      {bool caseSensitive = true}) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.matches(
        property: r'bike',
        wildcard: pattern,
        caseSensitive: caseSensitive,
      ));
    });
  }

  QueryBuilder<SaleTaxRecord, SaleTaxRecord, QAfterFilterCondition>
      bikeIsEmpty() {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.equalTo(
        property: r'bike',
        value: '',
      ));
    });
  }

  QueryBuilder<SaleTaxRecord, SaleTaxRecord, QAfterFilterCondition>
      bikeIsNotEmpty() {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.greaterThan(
        property: r'bike',
        value: '',
      ));
    });
  }

  QueryBuilder<SaleTaxRecord, SaleTaxRecord, QAfterFilterCondition>
      branchIdEqualTo(
    String value, {
    bool caseSensitive = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.equalTo(
        property: r'branchId',
        value: value,
        caseSensitive: caseSensitive,
      ));
    });
  }

  QueryBuilder<SaleTaxRecord, SaleTaxRecord, QAfterFilterCondition>
      branchIdGreaterThan(
    String value, {
    bool include = false,
    bool caseSensitive = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.greaterThan(
        include: include,
        property: r'branchId',
        value: value,
        caseSensitive: caseSensitive,
      ));
    });
  }

  QueryBuilder<SaleTaxRecord, SaleTaxRecord, QAfterFilterCondition>
      branchIdLessThan(
    String value, {
    bool include = false,
    bool caseSensitive = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.lessThan(
        include: include,
        property: r'branchId',
        value: value,
        caseSensitive: caseSensitive,
      ));
    });
  }

  QueryBuilder<SaleTaxRecord, SaleTaxRecord, QAfterFilterCondition>
      branchIdBetween(
    String lower,
    String upper, {
    bool includeLower = true,
    bool includeUpper = true,
    bool caseSensitive = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.between(
        property: r'branchId',
        lower: lower,
        includeLower: includeLower,
        upper: upper,
        includeUpper: includeUpper,
        caseSensitive: caseSensitive,
      ));
    });
  }

  QueryBuilder<SaleTaxRecord, SaleTaxRecord, QAfterFilterCondition>
      branchIdStartsWith(
    String value, {
    bool caseSensitive = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.startsWith(
        property: r'branchId',
        value: value,
        caseSensitive: caseSensitive,
      ));
    });
  }

  QueryBuilder<SaleTaxRecord, SaleTaxRecord, QAfterFilterCondition>
      branchIdEndsWith(
    String value, {
    bool caseSensitive = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.endsWith(
        property: r'branchId',
        value: value,
        caseSensitive: caseSensitive,
      ));
    });
  }

  QueryBuilder<SaleTaxRecord, SaleTaxRecord, QAfterFilterCondition>
      branchIdContains(String value, {bool caseSensitive = true}) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.contains(
        property: r'branchId',
        value: value,
        caseSensitive: caseSensitive,
      ));
    });
  }

  QueryBuilder<SaleTaxRecord, SaleTaxRecord, QAfterFilterCondition>
      branchIdMatches(String pattern, {bool caseSensitive = true}) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.matches(
        property: r'branchId',
        wildcard: pattern,
        caseSensitive: caseSensitive,
      ));
    });
  }

  QueryBuilder<SaleTaxRecord, SaleTaxRecord, QAfterFilterCondition>
      branchIdIsEmpty() {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.equalTo(
        property: r'branchId',
        value: '',
      ));
    });
  }

  QueryBuilder<SaleTaxRecord, SaleTaxRecord, QAfterFilterCondition>
      branchIdIsNotEmpty() {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.greaterThan(
        property: r'branchId',
        value: '',
      ));
    });
  }

  QueryBuilder<SaleTaxRecord, SaleTaxRecord, QAfterFilterCondition>
      cancellationReasonIsNull() {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(const FilterCondition.isNull(
        property: r'cancellationReason',
      ));
    });
  }

  QueryBuilder<SaleTaxRecord, SaleTaxRecord, QAfterFilterCondition>
      cancellationReasonIsNotNull() {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(const FilterCondition.isNotNull(
        property: r'cancellationReason',
      ));
    });
  }

  QueryBuilder<SaleTaxRecord, SaleTaxRecord, QAfterFilterCondition>
      cancellationReasonEqualTo(
    String? value, {
    bool caseSensitive = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.equalTo(
        property: r'cancellationReason',
        value: value,
        caseSensitive: caseSensitive,
      ));
    });
  }

  QueryBuilder<SaleTaxRecord, SaleTaxRecord, QAfterFilterCondition>
      cancellationReasonGreaterThan(
    String? value, {
    bool include = false,
    bool caseSensitive = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.greaterThan(
        include: include,
        property: r'cancellationReason',
        value: value,
        caseSensitive: caseSensitive,
      ));
    });
  }

  QueryBuilder<SaleTaxRecord, SaleTaxRecord, QAfterFilterCondition>
      cancellationReasonLessThan(
    String? value, {
    bool include = false,
    bool caseSensitive = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.lessThan(
        include: include,
        property: r'cancellationReason',
        value: value,
        caseSensitive: caseSensitive,
      ));
    });
  }

  QueryBuilder<SaleTaxRecord, SaleTaxRecord, QAfterFilterCondition>
      cancellationReasonBetween(
    String? lower,
    String? upper, {
    bool includeLower = true,
    bool includeUpper = true,
    bool caseSensitive = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.between(
        property: r'cancellationReason',
        lower: lower,
        includeLower: includeLower,
        upper: upper,
        includeUpper: includeUpper,
        caseSensitive: caseSensitive,
      ));
    });
  }

  QueryBuilder<SaleTaxRecord, SaleTaxRecord, QAfterFilterCondition>
      cancellationReasonStartsWith(
    String value, {
    bool caseSensitive = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.startsWith(
        property: r'cancellationReason',
        value: value,
        caseSensitive: caseSensitive,
      ));
    });
  }

  QueryBuilder<SaleTaxRecord, SaleTaxRecord, QAfterFilterCondition>
      cancellationReasonEndsWith(
    String value, {
    bool caseSensitive = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.endsWith(
        property: r'cancellationReason',
        value: value,
        caseSensitive: caseSensitive,
      ));
    });
  }

  QueryBuilder<SaleTaxRecord, SaleTaxRecord, QAfterFilterCondition>
      cancellationReasonContains(String value, {bool caseSensitive = true}) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.contains(
        property: r'cancellationReason',
        value: value,
        caseSensitive: caseSensitive,
      ));
    });
  }

  QueryBuilder<SaleTaxRecord, SaleTaxRecord, QAfterFilterCondition>
      cancellationReasonMatches(String pattern, {bool caseSensitive = true}) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.matches(
        property: r'cancellationReason',
        wildcard: pattern,
        caseSensitive: caseSensitive,
      ));
    });
  }

  QueryBuilder<SaleTaxRecord, SaleTaxRecord, QAfterFilterCondition>
      cancellationReasonIsEmpty() {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.equalTo(
        property: r'cancellationReason',
        value: '',
      ));
    });
  }

  QueryBuilder<SaleTaxRecord, SaleTaxRecord, QAfterFilterCondition>
      cancellationReasonIsNotEmpty() {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.greaterThan(
        property: r'cancellationReason',
        value: '',
      ));
    });
  }

  QueryBuilder<SaleTaxRecord, SaleTaxRecord, QAfterFilterCondition>
      cancelledAtIsNull() {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(const FilterCondition.isNull(
        property: r'cancelledAt',
      ));
    });
  }

  QueryBuilder<SaleTaxRecord, SaleTaxRecord, QAfterFilterCondition>
      cancelledAtIsNotNull() {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(const FilterCondition.isNotNull(
        property: r'cancelledAt',
      ));
    });
  }

  QueryBuilder<SaleTaxRecord, SaleTaxRecord, QAfterFilterCondition>
      cancelledAtEqualTo(DateTime? value) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.equalTo(
        property: r'cancelledAt',
        value: value,
      ));
    });
  }

  QueryBuilder<SaleTaxRecord, SaleTaxRecord, QAfterFilterCondition>
      cancelledAtGreaterThan(
    DateTime? value, {
    bool include = false,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.greaterThan(
        include: include,
        property: r'cancelledAt',
        value: value,
      ));
    });
  }

  QueryBuilder<SaleTaxRecord, SaleTaxRecord, QAfterFilterCondition>
      cancelledAtLessThan(
    DateTime? value, {
    bool include = false,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.lessThan(
        include: include,
        property: r'cancelledAt',
        value: value,
      ));
    });
  }

  QueryBuilder<SaleTaxRecord, SaleTaxRecord, QAfterFilterCondition>
      cancelledAtBetween(
    DateTime? lower,
    DateTime? upper, {
    bool includeLower = true,
    bool includeUpper = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.between(
        property: r'cancelledAt',
        lower: lower,
        includeLower: includeLower,
        upper: upper,
        includeUpper: includeUpper,
      ));
    });
  }

  QueryBuilder<SaleTaxRecord, SaleTaxRecord, QAfterFilterCondition>
      cancelledByIsNull() {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(const FilterCondition.isNull(
        property: r'cancelledBy',
      ));
    });
  }

  QueryBuilder<SaleTaxRecord, SaleTaxRecord, QAfterFilterCondition>
      cancelledByIsNotNull() {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(const FilterCondition.isNotNull(
        property: r'cancelledBy',
      ));
    });
  }

  QueryBuilder<SaleTaxRecord, SaleTaxRecord, QAfterFilterCondition>
      cancelledByEqualTo(
    String? value, {
    bool caseSensitive = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.equalTo(
        property: r'cancelledBy',
        value: value,
        caseSensitive: caseSensitive,
      ));
    });
  }

  QueryBuilder<SaleTaxRecord, SaleTaxRecord, QAfterFilterCondition>
      cancelledByGreaterThan(
    String? value, {
    bool include = false,
    bool caseSensitive = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.greaterThan(
        include: include,
        property: r'cancelledBy',
        value: value,
        caseSensitive: caseSensitive,
      ));
    });
  }

  QueryBuilder<SaleTaxRecord, SaleTaxRecord, QAfterFilterCondition>
      cancelledByLessThan(
    String? value, {
    bool include = false,
    bool caseSensitive = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.lessThan(
        include: include,
        property: r'cancelledBy',
        value: value,
        caseSensitive: caseSensitive,
      ));
    });
  }

  QueryBuilder<SaleTaxRecord, SaleTaxRecord, QAfterFilterCondition>
      cancelledByBetween(
    String? lower,
    String? upper, {
    bool includeLower = true,
    bool includeUpper = true,
    bool caseSensitive = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.between(
        property: r'cancelledBy',
        lower: lower,
        includeLower: includeLower,
        upper: upper,
        includeUpper: includeUpper,
        caseSensitive: caseSensitive,
      ));
    });
  }

  QueryBuilder<SaleTaxRecord, SaleTaxRecord, QAfterFilterCondition>
      cancelledByStartsWith(
    String value, {
    bool caseSensitive = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.startsWith(
        property: r'cancelledBy',
        value: value,
        caseSensitive: caseSensitive,
      ));
    });
  }

  QueryBuilder<SaleTaxRecord, SaleTaxRecord, QAfterFilterCondition>
      cancelledByEndsWith(
    String value, {
    bool caseSensitive = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.endsWith(
        property: r'cancelledBy',
        value: value,
        caseSensitive: caseSensitive,
      ));
    });
  }

  QueryBuilder<SaleTaxRecord, SaleTaxRecord, QAfterFilterCondition>
      cancelledByContains(String value, {bool caseSensitive = true}) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.contains(
        property: r'cancelledBy',
        value: value,
        caseSensitive: caseSensitive,
      ));
    });
  }

  QueryBuilder<SaleTaxRecord, SaleTaxRecord, QAfterFilterCondition>
      cancelledByMatches(String pattern, {bool caseSensitive = true}) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.matches(
        property: r'cancelledBy',
        wildcard: pattern,
        caseSensitive: caseSensitive,
      ));
    });
  }

  QueryBuilder<SaleTaxRecord, SaleTaxRecord, QAfterFilterCondition>
      cancelledByIsEmpty() {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.equalTo(
        property: r'cancelledBy',
        value: '',
      ));
    });
  }

  QueryBuilder<SaleTaxRecord, SaleTaxRecord, QAfterFilterCondition>
      cancelledByIsNotEmpty() {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.greaterThan(
        property: r'cancelledBy',
        value: '',
      ));
    });
  }

  QueryBuilder<SaleTaxRecord, SaleTaxRecord, QAfterFilterCondition>
      customerEqualTo(
    String value, {
    bool caseSensitive = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.equalTo(
        property: r'customer',
        value: value,
        caseSensitive: caseSensitive,
      ));
    });
  }

  QueryBuilder<SaleTaxRecord, SaleTaxRecord, QAfterFilterCondition>
      customerGreaterThan(
    String value, {
    bool include = false,
    bool caseSensitive = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.greaterThan(
        include: include,
        property: r'customer',
        value: value,
        caseSensitive: caseSensitive,
      ));
    });
  }

  QueryBuilder<SaleTaxRecord, SaleTaxRecord, QAfterFilterCondition>
      customerLessThan(
    String value, {
    bool include = false,
    bool caseSensitive = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.lessThan(
        include: include,
        property: r'customer',
        value: value,
        caseSensitive: caseSensitive,
      ));
    });
  }

  QueryBuilder<SaleTaxRecord, SaleTaxRecord, QAfterFilterCondition>
      customerBetween(
    String lower,
    String upper, {
    bool includeLower = true,
    bool includeUpper = true,
    bool caseSensitive = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.between(
        property: r'customer',
        lower: lower,
        includeLower: includeLower,
        upper: upper,
        includeUpper: includeUpper,
        caseSensitive: caseSensitive,
      ));
    });
  }

  QueryBuilder<SaleTaxRecord, SaleTaxRecord, QAfterFilterCondition>
      customerStartsWith(
    String value, {
    bool caseSensitive = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.startsWith(
        property: r'customer',
        value: value,
        caseSensitive: caseSensitive,
      ));
    });
  }

  QueryBuilder<SaleTaxRecord, SaleTaxRecord, QAfterFilterCondition>
      customerEndsWith(
    String value, {
    bool caseSensitive = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.endsWith(
        property: r'customer',
        value: value,
        caseSensitive: caseSensitive,
      ));
    });
  }

  QueryBuilder<SaleTaxRecord, SaleTaxRecord, QAfterFilterCondition>
      customerContains(String value, {bool caseSensitive = true}) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.contains(
        property: r'customer',
        value: value,
        caseSensitive: caseSensitive,
      ));
    });
  }

  QueryBuilder<SaleTaxRecord, SaleTaxRecord, QAfterFilterCondition>
      customerMatches(String pattern, {bool caseSensitive = true}) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.matches(
        property: r'customer',
        wildcard: pattern,
        caseSensitive: caseSensitive,
      ));
    });
  }

  QueryBuilder<SaleTaxRecord, SaleTaxRecord, QAfterFilterCondition>
      customerIsEmpty() {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.equalTo(
        property: r'customer',
        value: '',
      ));
    });
  }

  QueryBuilder<SaleTaxRecord, SaleTaxRecord, QAfterFilterCondition>
      customerIsNotEmpty() {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.greaterThan(
        property: r'customer',
        value: '',
      ));
    });
  }

  QueryBuilder<SaleTaxRecord, SaleTaxRecord, QAfterFilterCondition>
      grossPaisaEqualTo(int value) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.equalTo(
        property: r'grossPaisa',
        value: value,
      ));
    });
  }

  QueryBuilder<SaleTaxRecord, SaleTaxRecord, QAfterFilterCondition>
      grossPaisaGreaterThan(
    int value, {
    bool include = false,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.greaterThan(
        include: include,
        property: r'grossPaisa',
        value: value,
      ));
    });
  }

  QueryBuilder<SaleTaxRecord, SaleTaxRecord, QAfterFilterCondition>
      grossPaisaLessThan(
    int value, {
    bool include = false,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.lessThan(
        include: include,
        property: r'grossPaisa',
        value: value,
      ));
    });
  }

  QueryBuilder<SaleTaxRecord, SaleTaxRecord, QAfterFilterCondition>
      grossPaisaBetween(
    int lower,
    int upper, {
    bool includeLower = true,
    bool includeUpper = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.between(
        property: r'grossPaisa',
        lower: lower,
        includeLower: includeLower,
        upper: upper,
        includeUpper: includeUpper,
      ));
    });
  }

  QueryBuilder<SaleTaxRecord, SaleTaxRecord, QAfterFilterCondition> idEqualTo(
      Id value) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.equalTo(
        property: r'id',
        value: value,
      ));
    });
  }

  QueryBuilder<SaleTaxRecord, SaleTaxRecord, QAfterFilterCondition>
      idGreaterThan(
    Id value, {
    bool include = false,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.greaterThan(
        include: include,
        property: r'id',
        value: value,
      ));
    });
  }

  QueryBuilder<SaleTaxRecord, SaleTaxRecord, QAfterFilterCondition> idLessThan(
    Id value, {
    bool include = false,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.lessThan(
        include: include,
        property: r'id',
        value: value,
      ));
    });
  }

  QueryBuilder<SaleTaxRecord, SaleTaxRecord, QAfterFilterCondition> idBetween(
    Id lower,
    Id upper, {
    bool includeLower = true,
    bool includeUpper = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.between(
        property: r'id',
        lower: lower,
        includeLower: includeLower,
        upper: upper,
        includeUpper: includeUpper,
      ));
    });
  }

  QueryBuilder<SaleTaxRecord, SaleTaxRecord, QAfterFilterCondition>
      installmentEqualTo(bool value) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.equalTo(
        property: r'installment',
        value: value,
      ));
    });
  }

  QueryBuilder<SaleTaxRecord, SaleTaxRecord, QAfterFilterCondition>
      issuedAtEqualTo(DateTime value) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.equalTo(
        property: r'issuedAt',
        value: value,
      ));
    });
  }

  QueryBuilder<SaleTaxRecord, SaleTaxRecord, QAfterFilterCondition>
      issuedAtGreaterThan(
    DateTime value, {
    bool include = false,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.greaterThan(
        include: include,
        property: r'issuedAt',
        value: value,
      ));
    });
  }

  QueryBuilder<SaleTaxRecord, SaleTaxRecord, QAfterFilterCondition>
      issuedAtLessThan(
    DateTime value, {
    bool include = false,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.lessThan(
        include: include,
        property: r'issuedAt',
        value: value,
      ));
    });
  }

  QueryBuilder<SaleTaxRecord, SaleTaxRecord, QAfterFilterCondition>
      issuedAtBetween(
    DateTime lower,
    DateTime upper, {
    bool includeLower = true,
    bool includeUpper = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.between(
        property: r'issuedAt',
        lower: lower,
        includeLower: includeLower,
        upper: upper,
        includeUpper: includeUpper,
      ));
    });
  }

  QueryBuilder<SaleTaxRecord, SaleTaxRecord, QAfterFilterCondition>
      linesLengthEqualTo(int length) {
    return QueryBuilder.apply(this, (query) {
      return query.listLength(
        r'lines',
        length,
        true,
        length,
        true,
      );
    });
  }

  QueryBuilder<SaleTaxRecord, SaleTaxRecord, QAfterFilterCondition>
      linesIsEmpty() {
    return QueryBuilder.apply(this, (query) {
      return query.listLength(
        r'lines',
        0,
        true,
        0,
        true,
      );
    });
  }

  QueryBuilder<SaleTaxRecord, SaleTaxRecord, QAfterFilterCondition>
      linesIsNotEmpty() {
    return QueryBuilder.apply(this, (query) {
      return query.listLength(
        r'lines',
        0,
        false,
        999999,
        true,
      );
    });
  }

  QueryBuilder<SaleTaxRecord, SaleTaxRecord, QAfterFilterCondition>
      linesLengthLessThan(
    int length, {
    bool include = false,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.listLength(
        r'lines',
        0,
        true,
        length,
        include,
      );
    });
  }

  QueryBuilder<SaleTaxRecord, SaleTaxRecord, QAfterFilterCondition>
      linesLengthGreaterThan(
    int length, {
    bool include = false,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.listLength(
        r'lines',
        length,
        include,
        999999,
        true,
      );
    });
  }

  QueryBuilder<SaleTaxRecord, SaleTaxRecord, QAfterFilterCondition>
      linesLengthBetween(
    int lower,
    int upper, {
    bool includeLower = true,
    bool includeUpper = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.listLength(
        r'lines',
        lower,
        includeLower,
        upper,
        includeUpper,
      );
    });
  }

  QueryBuilder<SaleTaxRecord, SaleTaxRecord, QAfterFilterCondition>
      netPaisaEqualTo(int value) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.equalTo(
        property: r'netPaisa',
        value: value,
      ));
    });
  }

  QueryBuilder<SaleTaxRecord, SaleTaxRecord, QAfterFilterCondition>
      netPaisaGreaterThan(
    int value, {
    bool include = false,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.greaterThan(
        include: include,
        property: r'netPaisa',
        value: value,
      ));
    });
  }

  QueryBuilder<SaleTaxRecord, SaleTaxRecord, QAfterFilterCondition>
      netPaisaLessThan(
    int value, {
    bool include = false,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.lessThan(
        include: include,
        property: r'netPaisa',
        value: value,
      ));
    });
  }

  QueryBuilder<SaleTaxRecord, SaleTaxRecord, QAfterFilterCondition>
      netPaisaBetween(
    int lower,
    int upper, {
    bool includeLower = true,
    bool includeUpper = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.between(
        property: r'netPaisa',
        lower: lower,
        includeLower: includeLower,
        upper: upper,
        includeUpper: includeUpper,
      ));
    });
  }

  QueryBuilder<SaleTaxRecord, SaleTaxRecord, QAfterFilterCondition>
      originalMonthlyPaisaIsNull() {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(const FilterCondition.isNull(
        property: r'originalMonthlyPaisa',
      ));
    });
  }

  QueryBuilder<SaleTaxRecord, SaleTaxRecord, QAfterFilterCondition>
      originalMonthlyPaisaIsNotNull() {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(const FilterCondition.isNotNull(
        property: r'originalMonthlyPaisa',
      ));
    });
  }

  QueryBuilder<SaleTaxRecord, SaleTaxRecord, QAfterFilterCondition>
      originalMonthlyPaisaEqualTo(int? value) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.equalTo(
        property: r'originalMonthlyPaisa',
        value: value,
      ));
    });
  }

  QueryBuilder<SaleTaxRecord, SaleTaxRecord, QAfterFilterCondition>
      originalMonthlyPaisaGreaterThan(
    int? value, {
    bool include = false,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.greaterThan(
        include: include,
        property: r'originalMonthlyPaisa',
        value: value,
      ));
    });
  }

  QueryBuilder<SaleTaxRecord, SaleTaxRecord, QAfterFilterCondition>
      originalMonthlyPaisaLessThan(
    int? value, {
    bool include = false,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.lessThan(
        include: include,
        property: r'originalMonthlyPaisa',
        value: value,
      ));
    });
  }

  QueryBuilder<SaleTaxRecord, SaleTaxRecord, QAfterFilterCondition>
      originalMonthlyPaisaBetween(
    int? lower,
    int? upper, {
    bool includeLower = true,
    bool includeUpper = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.between(
        property: r'originalMonthlyPaisa',
        lower: lower,
        includeLower: includeLower,
        upper: upper,
        includeUpper: includeUpper,
      ));
    });
  }

  QueryBuilder<SaleTaxRecord, SaleTaxRecord, QAfterFilterCondition>
      originalMonthsIsNull() {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(const FilterCondition.isNull(
        property: r'originalMonths',
      ));
    });
  }

  QueryBuilder<SaleTaxRecord, SaleTaxRecord, QAfterFilterCondition>
      originalMonthsIsNotNull() {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(const FilterCondition.isNotNull(
        property: r'originalMonths',
      ));
    });
  }

  QueryBuilder<SaleTaxRecord, SaleTaxRecord, QAfterFilterCondition>
      originalMonthsEqualTo(int? value) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.equalTo(
        property: r'originalMonths',
        value: value,
      ));
    });
  }

  QueryBuilder<SaleTaxRecord, SaleTaxRecord, QAfterFilterCondition>
      originalMonthsGreaterThan(
    int? value, {
    bool include = false,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.greaterThan(
        include: include,
        property: r'originalMonths',
        value: value,
      ));
    });
  }

  QueryBuilder<SaleTaxRecord, SaleTaxRecord, QAfterFilterCondition>
      originalMonthsLessThan(
    int? value, {
    bool include = false,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.lessThan(
        include: include,
        property: r'originalMonths',
        value: value,
      ));
    });
  }

  QueryBuilder<SaleTaxRecord, SaleTaxRecord, QAfterFilterCondition>
      originalMonthsBetween(
    int? lower,
    int? upper, {
    bool includeLower = true,
    bool includeUpper = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.between(
        property: r'originalMonths',
        lower: lower,
        includeLower: includeLower,
        upper: upper,
        includeUpper: includeUpper,
      ));
    });
  }

  QueryBuilder<SaleTaxRecord, SaleTaxRecord, QAfterFilterCondition>
      priceModeEqualTo(TaxPriceMode value) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.equalTo(
        property: r'priceMode',
        value: value,
      ));
    });
  }

  QueryBuilder<SaleTaxRecord, SaleTaxRecord, QAfterFilterCondition>
      priceModeGreaterThan(
    TaxPriceMode value, {
    bool include = false,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.greaterThan(
        include: include,
        property: r'priceMode',
        value: value,
      ));
    });
  }

  QueryBuilder<SaleTaxRecord, SaleTaxRecord, QAfterFilterCondition>
      priceModeLessThan(
    TaxPriceMode value, {
    bool include = false,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.lessThan(
        include: include,
        property: r'priceMode',
        value: value,
      ));
    });
  }

  QueryBuilder<SaleTaxRecord, SaleTaxRecord, QAfterFilterCondition>
      priceModeBetween(
    TaxPriceMode lower,
    TaxPriceMode upper, {
    bool includeLower = true,
    bool includeUpper = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.between(
        property: r'priceMode',
        lower: lower,
        includeLower: includeLower,
        upper: upper,
        includeUpper: includeUpper,
      ));
    });
  }

  QueryBuilder<SaleTaxRecord, SaleTaxRecord, QAfterFilterCondition>
      receiptNumberEqualTo(
    String value, {
    bool caseSensitive = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.equalTo(
        property: r'receiptNumber',
        value: value,
        caseSensitive: caseSensitive,
      ));
    });
  }

  QueryBuilder<SaleTaxRecord, SaleTaxRecord, QAfterFilterCondition>
      receiptNumberGreaterThan(
    String value, {
    bool include = false,
    bool caseSensitive = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.greaterThan(
        include: include,
        property: r'receiptNumber',
        value: value,
        caseSensitive: caseSensitive,
      ));
    });
  }

  QueryBuilder<SaleTaxRecord, SaleTaxRecord, QAfterFilterCondition>
      receiptNumberLessThan(
    String value, {
    bool include = false,
    bool caseSensitive = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.lessThan(
        include: include,
        property: r'receiptNumber',
        value: value,
        caseSensitive: caseSensitive,
      ));
    });
  }

  QueryBuilder<SaleTaxRecord, SaleTaxRecord, QAfterFilterCondition>
      receiptNumberBetween(
    String lower,
    String upper, {
    bool includeLower = true,
    bool includeUpper = true,
    bool caseSensitive = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.between(
        property: r'receiptNumber',
        lower: lower,
        includeLower: includeLower,
        upper: upper,
        includeUpper: includeUpper,
        caseSensitive: caseSensitive,
      ));
    });
  }

  QueryBuilder<SaleTaxRecord, SaleTaxRecord, QAfterFilterCondition>
      receiptNumberStartsWith(
    String value, {
    bool caseSensitive = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.startsWith(
        property: r'receiptNumber',
        value: value,
        caseSensitive: caseSensitive,
      ));
    });
  }

  QueryBuilder<SaleTaxRecord, SaleTaxRecord, QAfterFilterCondition>
      receiptNumberEndsWith(
    String value, {
    bool caseSensitive = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.endsWith(
        property: r'receiptNumber',
        value: value,
        caseSensitive: caseSensitive,
      ));
    });
  }

  QueryBuilder<SaleTaxRecord, SaleTaxRecord, QAfterFilterCondition>
      receiptNumberContains(String value, {bool caseSensitive = true}) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.contains(
        property: r'receiptNumber',
        value: value,
        caseSensitive: caseSensitive,
      ));
    });
  }

  QueryBuilder<SaleTaxRecord, SaleTaxRecord, QAfterFilterCondition>
      receiptNumberMatches(String pattern, {bool caseSensitive = true}) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.matches(
        property: r'receiptNumber',
        wildcard: pattern,
        caseSensitive: caseSensitive,
      ));
    });
  }

  QueryBuilder<SaleTaxRecord, SaleTaxRecord, QAfterFilterCondition>
      receiptNumberIsEmpty() {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.equalTo(
        property: r'receiptNumber',
        value: '',
      ));
    });
  }

  QueryBuilder<SaleTaxRecord, SaleTaxRecord, QAfterFilterCondition>
      receiptNumberIsNotEmpty() {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.greaterThan(
        property: r'receiptNumber',
        value: '',
      ));
    });
  }

  QueryBuilder<SaleTaxRecord, SaleTaxRecord, QAfterFilterCondition>
      saleIdEqualTo(int value) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.equalTo(
        property: r'saleId',
        value: value,
      ));
    });
  }

  QueryBuilder<SaleTaxRecord, SaleTaxRecord, QAfterFilterCondition>
      saleIdGreaterThan(
    int value, {
    bool include = false,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.greaterThan(
        include: include,
        property: r'saleId',
        value: value,
      ));
    });
  }

  QueryBuilder<SaleTaxRecord, SaleTaxRecord, QAfterFilterCondition>
      saleIdLessThan(
    int value, {
    bool include = false,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.lessThan(
        include: include,
        property: r'saleId',
        value: value,
      ));
    });
  }

  QueryBuilder<SaleTaxRecord, SaleTaxRecord, QAfterFilterCondition>
      saleIdBetween(
    int lower,
    int upper, {
    bool includeLower = true,
    bool includeUpper = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.between(
        property: r'saleId',
        lower: lower,
        includeLower: includeLower,
        upper: upper,
        includeUpper: includeUpper,
      ));
    });
  }

  QueryBuilder<SaleTaxRecord, SaleTaxRecord, QAfterFilterCondition>
      saleUidEqualTo(
    String value, {
    bool caseSensitive = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.equalTo(
        property: r'saleUid',
        value: value,
        caseSensitive: caseSensitive,
      ));
    });
  }

  QueryBuilder<SaleTaxRecord, SaleTaxRecord, QAfterFilterCondition>
      saleUidGreaterThan(
    String value, {
    bool include = false,
    bool caseSensitive = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.greaterThan(
        include: include,
        property: r'saleUid',
        value: value,
        caseSensitive: caseSensitive,
      ));
    });
  }

  QueryBuilder<SaleTaxRecord, SaleTaxRecord, QAfterFilterCondition>
      saleUidLessThan(
    String value, {
    bool include = false,
    bool caseSensitive = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.lessThan(
        include: include,
        property: r'saleUid',
        value: value,
        caseSensitive: caseSensitive,
      ));
    });
  }

  QueryBuilder<SaleTaxRecord, SaleTaxRecord, QAfterFilterCondition>
      saleUidBetween(
    String lower,
    String upper, {
    bool includeLower = true,
    bool includeUpper = true,
    bool caseSensitive = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.between(
        property: r'saleUid',
        lower: lower,
        includeLower: includeLower,
        upper: upper,
        includeUpper: includeUpper,
        caseSensitive: caseSensitive,
      ));
    });
  }

  QueryBuilder<SaleTaxRecord, SaleTaxRecord, QAfterFilterCondition>
      saleUidStartsWith(
    String value, {
    bool caseSensitive = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.startsWith(
        property: r'saleUid',
        value: value,
        caseSensitive: caseSensitive,
      ));
    });
  }

  QueryBuilder<SaleTaxRecord, SaleTaxRecord, QAfterFilterCondition>
      saleUidEndsWith(
    String value, {
    bool caseSensitive = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.endsWith(
        property: r'saleUid',
        value: value,
        caseSensitive: caseSensitive,
      ));
    });
  }

  QueryBuilder<SaleTaxRecord, SaleTaxRecord, QAfterFilterCondition>
      saleUidContains(String value, {bool caseSensitive = true}) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.contains(
        property: r'saleUid',
        value: value,
        caseSensitive: caseSensitive,
      ));
    });
  }

  QueryBuilder<SaleTaxRecord, SaleTaxRecord, QAfterFilterCondition>
      saleUidMatches(String pattern, {bool caseSensitive = true}) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.matches(
        property: r'saleUid',
        wildcard: pattern,
        caseSensitive: caseSensitive,
      ));
    });
  }

  QueryBuilder<SaleTaxRecord, SaleTaxRecord, QAfterFilterCondition>
      saleUidIsEmpty() {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.equalTo(
        property: r'saleUid',
        value: '',
      ));
    });
  }

  QueryBuilder<SaleTaxRecord, SaleTaxRecord, QAfterFilterCondition>
      saleUidIsNotEmpty() {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.greaterThan(
        property: r'saleUid',
        value: '',
      ));
    });
  }

  QueryBuilder<SaleTaxRecord, SaleTaxRecord, QAfterFilterCondition> strnEqualTo(
    String value, {
    bool caseSensitive = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.equalTo(
        property: r'strn',
        value: value,
        caseSensitive: caseSensitive,
      ));
    });
  }

  QueryBuilder<SaleTaxRecord, SaleTaxRecord, QAfterFilterCondition>
      strnGreaterThan(
    String value, {
    bool include = false,
    bool caseSensitive = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.greaterThan(
        include: include,
        property: r'strn',
        value: value,
        caseSensitive: caseSensitive,
      ));
    });
  }

  QueryBuilder<SaleTaxRecord, SaleTaxRecord, QAfterFilterCondition>
      strnLessThan(
    String value, {
    bool include = false,
    bool caseSensitive = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.lessThan(
        include: include,
        property: r'strn',
        value: value,
        caseSensitive: caseSensitive,
      ));
    });
  }

  QueryBuilder<SaleTaxRecord, SaleTaxRecord, QAfterFilterCondition> strnBetween(
    String lower,
    String upper, {
    bool includeLower = true,
    bool includeUpper = true,
    bool caseSensitive = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.between(
        property: r'strn',
        lower: lower,
        includeLower: includeLower,
        upper: upper,
        includeUpper: includeUpper,
        caseSensitive: caseSensitive,
      ));
    });
  }

  QueryBuilder<SaleTaxRecord, SaleTaxRecord, QAfterFilterCondition>
      strnStartsWith(
    String value, {
    bool caseSensitive = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.startsWith(
        property: r'strn',
        value: value,
        caseSensitive: caseSensitive,
      ));
    });
  }

  QueryBuilder<SaleTaxRecord, SaleTaxRecord, QAfterFilterCondition>
      strnEndsWith(
    String value, {
    bool caseSensitive = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.endsWith(
        property: r'strn',
        value: value,
        caseSensitive: caseSensitive,
      ));
    });
  }

  QueryBuilder<SaleTaxRecord, SaleTaxRecord, QAfterFilterCondition>
      strnContains(String value, {bool caseSensitive = true}) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.contains(
        property: r'strn',
        value: value,
        caseSensitive: caseSensitive,
      ));
    });
  }

  QueryBuilder<SaleTaxRecord, SaleTaxRecord, QAfterFilterCondition> strnMatches(
      String pattern,
      {bool caseSensitive = true}) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.matches(
        property: r'strn',
        wildcard: pattern,
        caseSensitive: caseSensitive,
      ));
    });
  }

  QueryBuilder<SaleTaxRecord, SaleTaxRecord, QAfterFilterCondition>
      strnIsEmpty() {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.equalTo(
        property: r'strn',
        value: '',
      ));
    });
  }

  QueryBuilder<SaleTaxRecord, SaleTaxRecord, QAfterFilterCondition>
      strnIsNotEmpty() {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.greaterThan(
        property: r'strn',
        value: '',
      ));
    });
  }

  QueryBuilder<SaleTaxRecord, SaleTaxRecord, QAfterFilterCondition>
      taxPaisaEqualTo(int value) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.equalTo(
        property: r'taxPaisa',
        value: value,
      ));
    });
  }

  QueryBuilder<SaleTaxRecord, SaleTaxRecord, QAfterFilterCondition>
      taxPaisaGreaterThan(
    int value, {
    bool include = false,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.greaterThan(
        include: include,
        property: r'taxPaisa',
        value: value,
      ));
    });
  }

  QueryBuilder<SaleTaxRecord, SaleTaxRecord, QAfterFilterCondition>
      taxPaisaLessThan(
    int value, {
    bool include = false,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.lessThan(
        include: include,
        property: r'taxPaisa',
        value: value,
      ));
    });
  }

  QueryBuilder<SaleTaxRecord, SaleTaxRecord, QAfterFilterCondition>
      taxPaisaBetween(
    int lower,
    int upper, {
    bool includeLower = true,
    bool includeUpper = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.between(
        property: r'taxPaisa',
        lower: lower,
        includeLower: includeLower,
        upper: upper,
        includeUpper: includeUpper,
      ));
    });
  }

  QueryBuilder<SaleTaxRecord, SaleTaxRecord, QAfterFilterCondition> uidEqualTo(
    String value, {
    bool caseSensitive = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.equalTo(
        property: r'uid',
        value: value,
        caseSensitive: caseSensitive,
      ));
    });
  }

  QueryBuilder<SaleTaxRecord, SaleTaxRecord, QAfterFilterCondition>
      uidGreaterThan(
    String value, {
    bool include = false,
    bool caseSensitive = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.greaterThan(
        include: include,
        property: r'uid',
        value: value,
        caseSensitive: caseSensitive,
      ));
    });
  }

  QueryBuilder<SaleTaxRecord, SaleTaxRecord, QAfterFilterCondition> uidLessThan(
    String value, {
    bool include = false,
    bool caseSensitive = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.lessThan(
        include: include,
        property: r'uid',
        value: value,
        caseSensitive: caseSensitive,
      ));
    });
  }

  QueryBuilder<SaleTaxRecord, SaleTaxRecord, QAfterFilterCondition> uidBetween(
    String lower,
    String upper, {
    bool includeLower = true,
    bool includeUpper = true,
    bool caseSensitive = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.between(
        property: r'uid',
        lower: lower,
        includeLower: includeLower,
        upper: upper,
        includeUpper: includeUpper,
        caseSensitive: caseSensitive,
      ));
    });
  }

  QueryBuilder<SaleTaxRecord, SaleTaxRecord, QAfterFilterCondition>
      uidStartsWith(
    String value, {
    bool caseSensitive = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.startsWith(
        property: r'uid',
        value: value,
        caseSensitive: caseSensitive,
      ));
    });
  }

  QueryBuilder<SaleTaxRecord, SaleTaxRecord, QAfterFilterCondition> uidEndsWith(
    String value, {
    bool caseSensitive = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.endsWith(
        property: r'uid',
        value: value,
        caseSensitive: caseSensitive,
      ));
    });
  }

  QueryBuilder<SaleTaxRecord, SaleTaxRecord, QAfterFilterCondition> uidContains(
      String value,
      {bool caseSensitive = true}) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.contains(
        property: r'uid',
        value: value,
        caseSensitive: caseSensitive,
      ));
    });
  }

  QueryBuilder<SaleTaxRecord, SaleTaxRecord, QAfterFilterCondition> uidMatches(
      String pattern,
      {bool caseSensitive = true}) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.matches(
        property: r'uid',
        wildcard: pattern,
        caseSensitive: caseSensitive,
      ));
    });
  }

  QueryBuilder<SaleTaxRecord, SaleTaxRecord, QAfterFilterCondition>
      uidIsEmpty() {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.equalTo(
        property: r'uid',
        value: '',
      ));
    });
  }

  QueryBuilder<SaleTaxRecord, SaleTaxRecord, QAfterFilterCondition>
      uidIsNotEmpty() {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.greaterThan(
        property: r'uid',
        value: '',
      ));
    });
  }

  QueryBuilder<SaleTaxRecord, SaleTaxRecord, QAfterFilterCondition>
      upfrontPaisaEqualTo(int value) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.equalTo(
        property: r'upfrontPaisa',
        value: value,
      ));
    });
  }

  QueryBuilder<SaleTaxRecord, SaleTaxRecord, QAfterFilterCondition>
      upfrontPaisaGreaterThan(
    int value, {
    bool include = false,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.greaterThan(
        include: include,
        property: r'upfrontPaisa',
        value: value,
      ));
    });
  }

  QueryBuilder<SaleTaxRecord, SaleTaxRecord, QAfterFilterCondition>
      upfrontPaisaLessThan(
    int value, {
    bool include = false,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.lessThan(
        include: include,
        property: r'upfrontPaisa',
        value: value,
      ));
    });
  }

  QueryBuilder<SaleTaxRecord, SaleTaxRecord, QAfterFilterCondition>
      upfrontPaisaBetween(
    int lower,
    int upper, {
    bool includeLower = true,
    bool includeUpper = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.between(
        property: r'upfrontPaisa',
        lower: lower,
        includeLower: includeLower,
        upper: upper,
        includeUpper: includeUpper,
      ));
    });
  }
}

extension SaleTaxRecordQueryObject
    on QueryBuilder<SaleTaxRecord, SaleTaxRecord, QFilterCondition> {
  QueryBuilder<SaleTaxRecord, SaleTaxRecord, QAfterFilterCondition>
      linesElement(FilterQuery<SaleTaxLine> q) {
    return QueryBuilder.apply(this, (query) {
      return query.object(q, r'lines');
    });
  }
}

extension SaleTaxRecordQueryLinks
    on QueryBuilder<SaleTaxRecord, SaleTaxRecord, QFilterCondition> {}

extension SaleTaxRecordQuerySortBy
    on QueryBuilder<SaleTaxRecord, SaleTaxRecord, QSortBy> {
  QueryBuilder<SaleTaxRecord, SaleTaxRecord, QAfterSortBy> sortByBike() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'bike', Sort.asc);
    });
  }

  QueryBuilder<SaleTaxRecord, SaleTaxRecord, QAfterSortBy> sortByBikeDesc() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'bike', Sort.desc);
    });
  }

  QueryBuilder<SaleTaxRecord, SaleTaxRecord, QAfterSortBy> sortByBranchId() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'branchId', Sort.asc);
    });
  }

  QueryBuilder<SaleTaxRecord, SaleTaxRecord, QAfterSortBy>
      sortByBranchIdDesc() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'branchId', Sort.desc);
    });
  }

  QueryBuilder<SaleTaxRecord, SaleTaxRecord, QAfterSortBy>
      sortByCancellationReason() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'cancellationReason', Sort.asc);
    });
  }

  QueryBuilder<SaleTaxRecord, SaleTaxRecord, QAfterSortBy>
      sortByCancellationReasonDesc() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'cancellationReason', Sort.desc);
    });
  }

  QueryBuilder<SaleTaxRecord, SaleTaxRecord, QAfterSortBy> sortByCancelledAt() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'cancelledAt', Sort.asc);
    });
  }

  QueryBuilder<SaleTaxRecord, SaleTaxRecord, QAfterSortBy>
      sortByCancelledAtDesc() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'cancelledAt', Sort.desc);
    });
  }

  QueryBuilder<SaleTaxRecord, SaleTaxRecord, QAfterSortBy> sortByCancelledBy() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'cancelledBy', Sort.asc);
    });
  }

  QueryBuilder<SaleTaxRecord, SaleTaxRecord, QAfterSortBy>
      sortByCancelledByDesc() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'cancelledBy', Sort.desc);
    });
  }

  QueryBuilder<SaleTaxRecord, SaleTaxRecord, QAfterSortBy> sortByCustomer() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'customer', Sort.asc);
    });
  }

  QueryBuilder<SaleTaxRecord, SaleTaxRecord, QAfterSortBy>
      sortByCustomerDesc() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'customer', Sort.desc);
    });
  }

  QueryBuilder<SaleTaxRecord, SaleTaxRecord, QAfterSortBy> sortByGrossPaisa() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'grossPaisa', Sort.asc);
    });
  }

  QueryBuilder<SaleTaxRecord, SaleTaxRecord, QAfterSortBy>
      sortByGrossPaisaDesc() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'grossPaisa', Sort.desc);
    });
  }

  QueryBuilder<SaleTaxRecord, SaleTaxRecord, QAfterSortBy> sortByInstallment() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'installment', Sort.asc);
    });
  }

  QueryBuilder<SaleTaxRecord, SaleTaxRecord, QAfterSortBy>
      sortByInstallmentDesc() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'installment', Sort.desc);
    });
  }

  QueryBuilder<SaleTaxRecord, SaleTaxRecord, QAfterSortBy> sortByIssuedAt() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'issuedAt', Sort.asc);
    });
  }

  QueryBuilder<SaleTaxRecord, SaleTaxRecord, QAfterSortBy>
      sortByIssuedAtDesc() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'issuedAt', Sort.desc);
    });
  }

  QueryBuilder<SaleTaxRecord, SaleTaxRecord, QAfterSortBy> sortByNetPaisa() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'netPaisa', Sort.asc);
    });
  }

  QueryBuilder<SaleTaxRecord, SaleTaxRecord, QAfterSortBy>
      sortByNetPaisaDesc() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'netPaisa', Sort.desc);
    });
  }

  QueryBuilder<SaleTaxRecord, SaleTaxRecord, QAfterSortBy>
      sortByOriginalMonthlyPaisa() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'originalMonthlyPaisa', Sort.asc);
    });
  }

  QueryBuilder<SaleTaxRecord, SaleTaxRecord, QAfterSortBy>
      sortByOriginalMonthlyPaisaDesc() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'originalMonthlyPaisa', Sort.desc);
    });
  }

  QueryBuilder<SaleTaxRecord, SaleTaxRecord, QAfterSortBy>
      sortByOriginalMonths() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'originalMonths', Sort.asc);
    });
  }

  QueryBuilder<SaleTaxRecord, SaleTaxRecord, QAfterSortBy>
      sortByOriginalMonthsDesc() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'originalMonths', Sort.desc);
    });
  }

  QueryBuilder<SaleTaxRecord, SaleTaxRecord, QAfterSortBy> sortByPriceMode() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'priceMode', Sort.asc);
    });
  }

  QueryBuilder<SaleTaxRecord, SaleTaxRecord, QAfterSortBy>
      sortByPriceModeDesc() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'priceMode', Sort.desc);
    });
  }

  QueryBuilder<SaleTaxRecord, SaleTaxRecord, QAfterSortBy>
      sortByReceiptNumber() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'receiptNumber', Sort.asc);
    });
  }

  QueryBuilder<SaleTaxRecord, SaleTaxRecord, QAfterSortBy>
      sortByReceiptNumberDesc() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'receiptNumber', Sort.desc);
    });
  }

  QueryBuilder<SaleTaxRecord, SaleTaxRecord, QAfterSortBy> sortBySaleId() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'saleId', Sort.asc);
    });
  }

  QueryBuilder<SaleTaxRecord, SaleTaxRecord, QAfterSortBy> sortBySaleIdDesc() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'saleId', Sort.desc);
    });
  }

  QueryBuilder<SaleTaxRecord, SaleTaxRecord, QAfterSortBy> sortBySaleUid() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'saleUid', Sort.asc);
    });
  }

  QueryBuilder<SaleTaxRecord, SaleTaxRecord, QAfterSortBy> sortBySaleUidDesc() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'saleUid', Sort.desc);
    });
  }

  QueryBuilder<SaleTaxRecord, SaleTaxRecord, QAfterSortBy> sortByStrn() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'strn', Sort.asc);
    });
  }

  QueryBuilder<SaleTaxRecord, SaleTaxRecord, QAfterSortBy> sortByStrnDesc() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'strn', Sort.desc);
    });
  }

  QueryBuilder<SaleTaxRecord, SaleTaxRecord, QAfterSortBy> sortByTaxPaisa() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'taxPaisa', Sort.asc);
    });
  }

  QueryBuilder<SaleTaxRecord, SaleTaxRecord, QAfterSortBy>
      sortByTaxPaisaDesc() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'taxPaisa', Sort.desc);
    });
  }

  QueryBuilder<SaleTaxRecord, SaleTaxRecord, QAfterSortBy> sortByUid() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'uid', Sort.asc);
    });
  }

  QueryBuilder<SaleTaxRecord, SaleTaxRecord, QAfterSortBy> sortByUidDesc() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'uid', Sort.desc);
    });
  }

  QueryBuilder<SaleTaxRecord, SaleTaxRecord, QAfterSortBy>
      sortByUpfrontPaisa() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'upfrontPaisa', Sort.asc);
    });
  }

  QueryBuilder<SaleTaxRecord, SaleTaxRecord, QAfterSortBy>
      sortByUpfrontPaisaDesc() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'upfrontPaisa', Sort.desc);
    });
  }
}

extension SaleTaxRecordQuerySortThenBy
    on QueryBuilder<SaleTaxRecord, SaleTaxRecord, QSortThenBy> {
  QueryBuilder<SaleTaxRecord, SaleTaxRecord, QAfterSortBy> thenByBike() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'bike', Sort.asc);
    });
  }

  QueryBuilder<SaleTaxRecord, SaleTaxRecord, QAfterSortBy> thenByBikeDesc() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'bike', Sort.desc);
    });
  }

  QueryBuilder<SaleTaxRecord, SaleTaxRecord, QAfterSortBy> thenByBranchId() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'branchId', Sort.asc);
    });
  }

  QueryBuilder<SaleTaxRecord, SaleTaxRecord, QAfterSortBy>
      thenByBranchIdDesc() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'branchId', Sort.desc);
    });
  }

  QueryBuilder<SaleTaxRecord, SaleTaxRecord, QAfterSortBy>
      thenByCancellationReason() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'cancellationReason', Sort.asc);
    });
  }

  QueryBuilder<SaleTaxRecord, SaleTaxRecord, QAfterSortBy>
      thenByCancellationReasonDesc() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'cancellationReason', Sort.desc);
    });
  }

  QueryBuilder<SaleTaxRecord, SaleTaxRecord, QAfterSortBy> thenByCancelledAt() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'cancelledAt', Sort.asc);
    });
  }

  QueryBuilder<SaleTaxRecord, SaleTaxRecord, QAfterSortBy>
      thenByCancelledAtDesc() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'cancelledAt', Sort.desc);
    });
  }

  QueryBuilder<SaleTaxRecord, SaleTaxRecord, QAfterSortBy> thenByCancelledBy() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'cancelledBy', Sort.asc);
    });
  }

  QueryBuilder<SaleTaxRecord, SaleTaxRecord, QAfterSortBy>
      thenByCancelledByDesc() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'cancelledBy', Sort.desc);
    });
  }

  QueryBuilder<SaleTaxRecord, SaleTaxRecord, QAfterSortBy> thenByCustomer() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'customer', Sort.asc);
    });
  }

  QueryBuilder<SaleTaxRecord, SaleTaxRecord, QAfterSortBy>
      thenByCustomerDesc() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'customer', Sort.desc);
    });
  }

  QueryBuilder<SaleTaxRecord, SaleTaxRecord, QAfterSortBy> thenByGrossPaisa() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'grossPaisa', Sort.asc);
    });
  }

  QueryBuilder<SaleTaxRecord, SaleTaxRecord, QAfterSortBy>
      thenByGrossPaisaDesc() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'grossPaisa', Sort.desc);
    });
  }

  QueryBuilder<SaleTaxRecord, SaleTaxRecord, QAfterSortBy> thenById() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'id', Sort.asc);
    });
  }

  QueryBuilder<SaleTaxRecord, SaleTaxRecord, QAfterSortBy> thenByIdDesc() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'id', Sort.desc);
    });
  }

  QueryBuilder<SaleTaxRecord, SaleTaxRecord, QAfterSortBy> thenByInstallment() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'installment', Sort.asc);
    });
  }

  QueryBuilder<SaleTaxRecord, SaleTaxRecord, QAfterSortBy>
      thenByInstallmentDesc() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'installment', Sort.desc);
    });
  }

  QueryBuilder<SaleTaxRecord, SaleTaxRecord, QAfterSortBy> thenByIssuedAt() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'issuedAt', Sort.asc);
    });
  }

  QueryBuilder<SaleTaxRecord, SaleTaxRecord, QAfterSortBy>
      thenByIssuedAtDesc() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'issuedAt', Sort.desc);
    });
  }

  QueryBuilder<SaleTaxRecord, SaleTaxRecord, QAfterSortBy> thenByNetPaisa() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'netPaisa', Sort.asc);
    });
  }

  QueryBuilder<SaleTaxRecord, SaleTaxRecord, QAfterSortBy>
      thenByNetPaisaDesc() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'netPaisa', Sort.desc);
    });
  }

  QueryBuilder<SaleTaxRecord, SaleTaxRecord, QAfterSortBy>
      thenByOriginalMonthlyPaisa() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'originalMonthlyPaisa', Sort.asc);
    });
  }

  QueryBuilder<SaleTaxRecord, SaleTaxRecord, QAfterSortBy>
      thenByOriginalMonthlyPaisaDesc() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'originalMonthlyPaisa', Sort.desc);
    });
  }

  QueryBuilder<SaleTaxRecord, SaleTaxRecord, QAfterSortBy>
      thenByOriginalMonths() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'originalMonths', Sort.asc);
    });
  }

  QueryBuilder<SaleTaxRecord, SaleTaxRecord, QAfterSortBy>
      thenByOriginalMonthsDesc() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'originalMonths', Sort.desc);
    });
  }

  QueryBuilder<SaleTaxRecord, SaleTaxRecord, QAfterSortBy> thenByPriceMode() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'priceMode', Sort.asc);
    });
  }

  QueryBuilder<SaleTaxRecord, SaleTaxRecord, QAfterSortBy>
      thenByPriceModeDesc() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'priceMode', Sort.desc);
    });
  }

  QueryBuilder<SaleTaxRecord, SaleTaxRecord, QAfterSortBy>
      thenByReceiptNumber() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'receiptNumber', Sort.asc);
    });
  }

  QueryBuilder<SaleTaxRecord, SaleTaxRecord, QAfterSortBy>
      thenByReceiptNumberDesc() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'receiptNumber', Sort.desc);
    });
  }

  QueryBuilder<SaleTaxRecord, SaleTaxRecord, QAfterSortBy> thenBySaleId() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'saleId', Sort.asc);
    });
  }

  QueryBuilder<SaleTaxRecord, SaleTaxRecord, QAfterSortBy> thenBySaleIdDesc() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'saleId', Sort.desc);
    });
  }

  QueryBuilder<SaleTaxRecord, SaleTaxRecord, QAfterSortBy> thenBySaleUid() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'saleUid', Sort.asc);
    });
  }

  QueryBuilder<SaleTaxRecord, SaleTaxRecord, QAfterSortBy> thenBySaleUidDesc() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'saleUid', Sort.desc);
    });
  }

  QueryBuilder<SaleTaxRecord, SaleTaxRecord, QAfterSortBy> thenByStrn() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'strn', Sort.asc);
    });
  }

  QueryBuilder<SaleTaxRecord, SaleTaxRecord, QAfterSortBy> thenByStrnDesc() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'strn', Sort.desc);
    });
  }

  QueryBuilder<SaleTaxRecord, SaleTaxRecord, QAfterSortBy> thenByTaxPaisa() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'taxPaisa', Sort.asc);
    });
  }

  QueryBuilder<SaleTaxRecord, SaleTaxRecord, QAfterSortBy>
      thenByTaxPaisaDesc() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'taxPaisa', Sort.desc);
    });
  }

  QueryBuilder<SaleTaxRecord, SaleTaxRecord, QAfterSortBy> thenByUid() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'uid', Sort.asc);
    });
  }

  QueryBuilder<SaleTaxRecord, SaleTaxRecord, QAfterSortBy> thenByUidDesc() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'uid', Sort.desc);
    });
  }

  QueryBuilder<SaleTaxRecord, SaleTaxRecord, QAfterSortBy>
      thenByUpfrontPaisa() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'upfrontPaisa', Sort.asc);
    });
  }

  QueryBuilder<SaleTaxRecord, SaleTaxRecord, QAfterSortBy>
      thenByUpfrontPaisaDesc() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'upfrontPaisa', Sort.desc);
    });
  }
}

extension SaleTaxRecordQueryWhereDistinct
    on QueryBuilder<SaleTaxRecord, SaleTaxRecord, QDistinct> {
  QueryBuilder<SaleTaxRecord, SaleTaxRecord, QDistinct> distinctByBike(
      {bool caseSensitive = true}) {
    return QueryBuilder.apply(this, (query) {
      return query.addDistinctBy(r'bike', caseSensitive: caseSensitive);
    });
  }

  QueryBuilder<SaleTaxRecord, SaleTaxRecord, QDistinct> distinctByBranchId(
      {bool caseSensitive = true}) {
    return QueryBuilder.apply(this, (query) {
      return query.addDistinctBy(r'branchId', caseSensitive: caseSensitive);
    });
  }

  QueryBuilder<SaleTaxRecord, SaleTaxRecord, QDistinct>
      distinctByCancellationReason({bool caseSensitive = true}) {
    return QueryBuilder.apply(this, (query) {
      return query.addDistinctBy(r'cancellationReason',
          caseSensitive: caseSensitive);
    });
  }

  QueryBuilder<SaleTaxRecord, SaleTaxRecord, QDistinct>
      distinctByCancelledAt() {
    return QueryBuilder.apply(this, (query) {
      return query.addDistinctBy(r'cancelledAt');
    });
  }

  QueryBuilder<SaleTaxRecord, SaleTaxRecord, QDistinct> distinctByCancelledBy(
      {bool caseSensitive = true}) {
    return QueryBuilder.apply(this, (query) {
      return query.addDistinctBy(r'cancelledBy', caseSensitive: caseSensitive);
    });
  }

  QueryBuilder<SaleTaxRecord, SaleTaxRecord, QDistinct> distinctByCustomer(
      {bool caseSensitive = true}) {
    return QueryBuilder.apply(this, (query) {
      return query.addDistinctBy(r'customer', caseSensitive: caseSensitive);
    });
  }

  QueryBuilder<SaleTaxRecord, SaleTaxRecord, QDistinct> distinctByGrossPaisa() {
    return QueryBuilder.apply(this, (query) {
      return query.addDistinctBy(r'grossPaisa');
    });
  }

  QueryBuilder<SaleTaxRecord, SaleTaxRecord, QDistinct>
      distinctByInstallment() {
    return QueryBuilder.apply(this, (query) {
      return query.addDistinctBy(r'installment');
    });
  }

  QueryBuilder<SaleTaxRecord, SaleTaxRecord, QDistinct> distinctByIssuedAt() {
    return QueryBuilder.apply(this, (query) {
      return query.addDistinctBy(r'issuedAt');
    });
  }

  QueryBuilder<SaleTaxRecord, SaleTaxRecord, QDistinct> distinctByNetPaisa() {
    return QueryBuilder.apply(this, (query) {
      return query.addDistinctBy(r'netPaisa');
    });
  }

  QueryBuilder<SaleTaxRecord, SaleTaxRecord, QDistinct>
      distinctByOriginalMonthlyPaisa() {
    return QueryBuilder.apply(this, (query) {
      return query.addDistinctBy(r'originalMonthlyPaisa');
    });
  }

  QueryBuilder<SaleTaxRecord, SaleTaxRecord, QDistinct>
      distinctByOriginalMonths() {
    return QueryBuilder.apply(this, (query) {
      return query.addDistinctBy(r'originalMonths');
    });
  }

  QueryBuilder<SaleTaxRecord, SaleTaxRecord, QDistinct> distinctByPriceMode() {
    return QueryBuilder.apply(this, (query) {
      return query.addDistinctBy(r'priceMode');
    });
  }

  QueryBuilder<SaleTaxRecord, SaleTaxRecord, QDistinct> distinctByReceiptNumber(
      {bool caseSensitive = true}) {
    return QueryBuilder.apply(this, (query) {
      return query.addDistinctBy(r'receiptNumber',
          caseSensitive: caseSensitive);
    });
  }

  QueryBuilder<SaleTaxRecord, SaleTaxRecord, QDistinct> distinctBySaleId() {
    return QueryBuilder.apply(this, (query) {
      return query.addDistinctBy(r'saleId');
    });
  }

  QueryBuilder<SaleTaxRecord, SaleTaxRecord, QDistinct> distinctBySaleUid(
      {bool caseSensitive = true}) {
    return QueryBuilder.apply(this, (query) {
      return query.addDistinctBy(r'saleUid', caseSensitive: caseSensitive);
    });
  }

  QueryBuilder<SaleTaxRecord, SaleTaxRecord, QDistinct> distinctByStrn(
      {bool caseSensitive = true}) {
    return QueryBuilder.apply(this, (query) {
      return query.addDistinctBy(r'strn', caseSensitive: caseSensitive);
    });
  }

  QueryBuilder<SaleTaxRecord, SaleTaxRecord, QDistinct> distinctByTaxPaisa() {
    return QueryBuilder.apply(this, (query) {
      return query.addDistinctBy(r'taxPaisa');
    });
  }

  QueryBuilder<SaleTaxRecord, SaleTaxRecord, QDistinct> distinctByUid(
      {bool caseSensitive = true}) {
    return QueryBuilder.apply(this, (query) {
      return query.addDistinctBy(r'uid', caseSensitive: caseSensitive);
    });
  }

  QueryBuilder<SaleTaxRecord, SaleTaxRecord, QDistinct>
      distinctByUpfrontPaisa() {
    return QueryBuilder.apply(this, (query) {
      return query.addDistinctBy(r'upfrontPaisa');
    });
  }
}

extension SaleTaxRecordQueryProperty
    on QueryBuilder<SaleTaxRecord, SaleTaxRecord, QQueryProperty> {
  QueryBuilder<SaleTaxRecord, int, QQueryOperations> idProperty() {
    return QueryBuilder.apply(this, (query) {
      return query.addPropertyName(r'id');
    });
  }

  QueryBuilder<SaleTaxRecord, String, QQueryOperations> bikeProperty() {
    return QueryBuilder.apply(this, (query) {
      return query.addPropertyName(r'bike');
    });
  }

  QueryBuilder<SaleTaxRecord, String, QQueryOperations> branchIdProperty() {
    return QueryBuilder.apply(this, (query) {
      return query.addPropertyName(r'branchId');
    });
  }

  QueryBuilder<SaleTaxRecord, String?, QQueryOperations>
      cancellationReasonProperty() {
    return QueryBuilder.apply(this, (query) {
      return query.addPropertyName(r'cancellationReason');
    });
  }

  QueryBuilder<SaleTaxRecord, DateTime?, QQueryOperations>
      cancelledAtProperty() {
    return QueryBuilder.apply(this, (query) {
      return query.addPropertyName(r'cancelledAt');
    });
  }

  QueryBuilder<SaleTaxRecord, String?, QQueryOperations> cancelledByProperty() {
    return QueryBuilder.apply(this, (query) {
      return query.addPropertyName(r'cancelledBy');
    });
  }

  QueryBuilder<SaleTaxRecord, String, QQueryOperations> customerProperty() {
    return QueryBuilder.apply(this, (query) {
      return query.addPropertyName(r'customer');
    });
  }

  QueryBuilder<SaleTaxRecord, int, QQueryOperations> grossPaisaProperty() {
    return QueryBuilder.apply(this, (query) {
      return query.addPropertyName(r'grossPaisa');
    });
  }

  QueryBuilder<SaleTaxRecord, bool, QQueryOperations> installmentProperty() {
    return QueryBuilder.apply(this, (query) {
      return query.addPropertyName(r'installment');
    });
  }

  QueryBuilder<SaleTaxRecord, DateTime, QQueryOperations> issuedAtProperty() {
    return QueryBuilder.apply(this, (query) {
      return query.addPropertyName(r'issuedAt');
    });
  }

  QueryBuilder<SaleTaxRecord, List<SaleTaxLine>, QQueryOperations>
      linesProperty() {
    return QueryBuilder.apply(this, (query) {
      return query.addPropertyName(r'lines');
    });
  }

  QueryBuilder<SaleTaxRecord, int, QQueryOperations> netPaisaProperty() {
    return QueryBuilder.apply(this, (query) {
      return query.addPropertyName(r'netPaisa');
    });
  }

  QueryBuilder<SaleTaxRecord, int?, QQueryOperations>
      originalMonthlyPaisaProperty() {
    return QueryBuilder.apply(this, (query) {
      return query.addPropertyName(r'originalMonthlyPaisa');
    });
  }

  QueryBuilder<SaleTaxRecord, int?, QQueryOperations> originalMonthsProperty() {
    return QueryBuilder.apply(this, (query) {
      return query.addPropertyName(r'originalMonths');
    });
  }

  QueryBuilder<SaleTaxRecord, TaxPriceMode, QQueryOperations>
      priceModeProperty() {
    return QueryBuilder.apply(this, (query) {
      return query.addPropertyName(r'priceMode');
    });
  }

  QueryBuilder<SaleTaxRecord, String, QQueryOperations>
      receiptNumberProperty() {
    return QueryBuilder.apply(this, (query) {
      return query.addPropertyName(r'receiptNumber');
    });
  }

  QueryBuilder<SaleTaxRecord, int, QQueryOperations> saleIdProperty() {
    return QueryBuilder.apply(this, (query) {
      return query.addPropertyName(r'saleId');
    });
  }

  QueryBuilder<SaleTaxRecord, String, QQueryOperations> saleUidProperty() {
    return QueryBuilder.apply(this, (query) {
      return query.addPropertyName(r'saleUid');
    });
  }

  QueryBuilder<SaleTaxRecord, String, QQueryOperations> strnProperty() {
    return QueryBuilder.apply(this, (query) {
      return query.addPropertyName(r'strn');
    });
  }

  QueryBuilder<SaleTaxRecord, int, QQueryOperations> taxPaisaProperty() {
    return QueryBuilder.apply(this, (query) {
      return query.addPropertyName(r'taxPaisa');
    });
  }

  QueryBuilder<SaleTaxRecord, String, QQueryOperations> uidProperty() {
    return QueryBuilder.apply(this, (query) {
      return query.addPropertyName(r'uid');
    });
  }

  QueryBuilder<SaleTaxRecord, int, QQueryOperations> upfrontPaisaProperty() {
    return QueryBuilder.apply(this, (query) {
      return query.addPropertyName(r'upfrontPaisa');
    });
  }
}

// coverage:ignore-file
// ignore_for_file: duplicate_ignore, non_constant_identifier_names, constant_identifier_names, invalid_use_of_protected_member, unnecessary_cast, prefer_const_constructors, lines_longer_than_80_chars, require_trailing_commas, inference_failure_on_function_invocation, unnecessary_parenthesis, unnecessary_raw_strings, unnecessary_null_checks, join_return_with_assignment, prefer_final_locals, avoid_js_rounded_ints, avoid_positional_boolean_parameters, always_specify_types, experimental_member_use

extension GetTaxRemittanceCollection on Isar {
  IsarCollection<TaxRemittance> get taxRemittances => this.collection();
}

const TaxRemittanceSchema = CollectionSchema(
  name: r'TaxRemittance',
  id: -1021934812624937577,
  properties: {
    r'amountPaisa': PropertySchema(
      id: 0,
      name: r'amountPaisa',
      type: IsarType.long,
    ),
    r'branchId': PropertySchema(
      id: 1,
      name: r'branchId',
      type: IsarType.string,
    ),
    r'date': PropertySchema(
      id: 2,
      name: r'date',
      type: IsarType.dateTime,
    ),
    r'federal': PropertySchema(
      id: 3,
      name: r'federal',
      type: IsarType.bool,
    ),
    r'reference': PropertySchema(
      id: 4,
      name: r'reference',
      type: IsarType.string,
    ),
    r'uid': PropertySchema(
      id: 5,
      name: r'uid',
      type: IsarType.string,
    )
  },
  estimateSize: _taxRemittanceEstimateSize,
  serialize: _taxRemittanceSerialize,
  deserialize: _taxRemittanceDeserialize,
  deserializeProp: _taxRemittanceDeserializeProp,
  idName: r'id',
  indexes: {
    r'uid': IndexSchema(
      id: 8193695471701937315,
      name: r'uid',
      unique: false,
      replace: false,
      properties: [
        IndexPropertySchema(
          name: r'uid',
          type: IndexType.hash,
          caseSensitive: true,
        )
      ],
    )
  },
  links: {},
  embeddedSchemas: {},
  getId: _taxRemittanceGetId,
  getLinks: _taxRemittanceGetLinks,
  attach: _taxRemittanceAttach,
  version: '3.4.1',
);

int _taxRemittanceEstimateSize(
  TaxRemittance object,
  List<int> offsets,
  Map<Type, List<int>> allOffsets,
) {
  var bytesCount = offsets.last;
  bytesCount += 3 + object.branchId.length * 3;
  bytesCount += 3 + object.reference.length * 3;
  bytesCount += 3 + object.uid.length * 3;
  return bytesCount;
}

void _taxRemittanceSerialize(
  TaxRemittance object,
  IsarWriter writer,
  List<int> offsets,
  Map<Type, List<int>> allOffsets,
) {
  writer.writeLong(offsets[0], object.amountPaisa);
  writer.writeString(offsets[1], object.branchId);
  writer.writeDateTime(offsets[2], object.date);
  writer.writeBool(offsets[3], object.federal);
  writer.writeString(offsets[4], object.reference);
  writer.writeString(offsets[5], object.uid);
}

TaxRemittance _taxRemittanceDeserialize(
  Id id,
  IsarReader reader,
  List<int> offsets,
  Map<Type, List<int>> allOffsets,
) {
  final object = TaxRemittance();
  object.amountPaisa = reader.readLong(offsets[0]);
  object.branchId = reader.readString(offsets[1]);
  object.date = reader.readDateTime(offsets[2]);
  object.federal = reader.readBool(offsets[3]);
  object.id = id;
  object.reference = reader.readString(offsets[4]);
  object.uid = reader.readString(offsets[5]);
  return object;
}

P _taxRemittanceDeserializeProp<P>(
  IsarReader reader,
  int propertyId,
  int offset,
  Map<Type, List<int>> allOffsets,
) {
  switch (propertyId) {
    case 0:
      return (reader.readLong(offset)) as P;
    case 1:
      return (reader.readString(offset)) as P;
    case 2:
      return (reader.readDateTime(offset)) as P;
    case 3:
      return (reader.readBool(offset)) as P;
    case 4:
      return (reader.readString(offset)) as P;
    case 5:
      return (reader.readString(offset)) as P;
    default:
      throw IsarError('Unknown property with id $propertyId');
  }
}

Id _taxRemittanceGetId(TaxRemittance object) {
  return object.id;
}

List<IsarLinkBase<dynamic>> _taxRemittanceGetLinks(TaxRemittance object) {
  return [];
}

void _taxRemittanceAttach(
    IsarCollection<dynamic> col, Id id, TaxRemittance object) {
  object.id = id;
}

extension TaxRemittanceQueryWhereSort
    on QueryBuilder<TaxRemittance, TaxRemittance, QWhere> {
  QueryBuilder<TaxRemittance, TaxRemittance, QAfterWhere> anyId() {
    return QueryBuilder.apply(this, (query) {
      return query.addWhereClause(const IdWhereClause.any());
    });
  }
}

extension TaxRemittanceQueryWhere
    on QueryBuilder<TaxRemittance, TaxRemittance, QWhereClause> {
  QueryBuilder<TaxRemittance, TaxRemittance, QAfterWhereClause> idEqualTo(
      Id id) {
    return QueryBuilder.apply(this, (query) {
      return query.addWhereClause(IdWhereClause.between(
        lower: id,
        upper: id,
      ));
    });
  }

  QueryBuilder<TaxRemittance, TaxRemittance, QAfterWhereClause> idNotEqualTo(
      Id id) {
    return QueryBuilder.apply(this, (query) {
      if (query.whereSort == Sort.asc) {
        return query
            .addWhereClause(
              IdWhereClause.lessThan(upper: id, includeUpper: false),
            )
            .addWhereClause(
              IdWhereClause.greaterThan(lower: id, includeLower: false),
            );
      } else {
        return query
            .addWhereClause(
              IdWhereClause.greaterThan(lower: id, includeLower: false),
            )
            .addWhereClause(
              IdWhereClause.lessThan(upper: id, includeUpper: false),
            );
      }
    });
  }

  QueryBuilder<TaxRemittance, TaxRemittance, QAfterWhereClause> idGreaterThan(
      Id id,
      {bool include = false}) {
    return QueryBuilder.apply(this, (query) {
      return query.addWhereClause(
        IdWhereClause.greaterThan(lower: id, includeLower: include),
      );
    });
  }

  QueryBuilder<TaxRemittance, TaxRemittance, QAfterWhereClause> idLessThan(
      Id id,
      {bool include = false}) {
    return QueryBuilder.apply(this, (query) {
      return query.addWhereClause(
        IdWhereClause.lessThan(upper: id, includeUpper: include),
      );
    });
  }

  QueryBuilder<TaxRemittance, TaxRemittance, QAfterWhereClause> idBetween(
    Id lowerId,
    Id upperId, {
    bool includeLower = true,
    bool includeUpper = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addWhereClause(IdWhereClause.between(
        lower: lowerId,
        includeLower: includeLower,
        upper: upperId,
        includeUpper: includeUpper,
      ));
    });
  }

  QueryBuilder<TaxRemittance, TaxRemittance, QAfterWhereClause> uidEqualTo(
      String uid) {
    return QueryBuilder.apply(this, (query) {
      return query.addWhereClause(IndexWhereClause.equalTo(
        indexName: r'uid',
        value: [uid],
      ));
    });
  }

  QueryBuilder<TaxRemittance, TaxRemittance, QAfterWhereClause> uidNotEqualTo(
      String uid) {
    return QueryBuilder.apply(this, (query) {
      if (query.whereSort == Sort.asc) {
        return query
            .addWhereClause(IndexWhereClause.between(
              indexName: r'uid',
              lower: [],
              upper: [uid],
              includeUpper: false,
            ))
            .addWhereClause(IndexWhereClause.between(
              indexName: r'uid',
              lower: [uid],
              includeLower: false,
              upper: [],
            ));
      } else {
        return query
            .addWhereClause(IndexWhereClause.between(
              indexName: r'uid',
              lower: [uid],
              includeLower: false,
              upper: [],
            ))
            .addWhereClause(IndexWhereClause.between(
              indexName: r'uid',
              lower: [],
              upper: [uid],
              includeUpper: false,
            ));
      }
    });
  }
}

extension TaxRemittanceQueryFilter
    on QueryBuilder<TaxRemittance, TaxRemittance, QFilterCondition> {
  QueryBuilder<TaxRemittance, TaxRemittance, QAfterFilterCondition>
      amountPaisaEqualTo(int value) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.equalTo(
        property: r'amountPaisa',
        value: value,
      ));
    });
  }

  QueryBuilder<TaxRemittance, TaxRemittance, QAfterFilterCondition>
      amountPaisaGreaterThan(
    int value, {
    bool include = false,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.greaterThan(
        include: include,
        property: r'amountPaisa',
        value: value,
      ));
    });
  }

  QueryBuilder<TaxRemittance, TaxRemittance, QAfterFilterCondition>
      amountPaisaLessThan(
    int value, {
    bool include = false,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.lessThan(
        include: include,
        property: r'amountPaisa',
        value: value,
      ));
    });
  }

  QueryBuilder<TaxRemittance, TaxRemittance, QAfterFilterCondition>
      amountPaisaBetween(
    int lower,
    int upper, {
    bool includeLower = true,
    bool includeUpper = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.between(
        property: r'amountPaisa',
        lower: lower,
        includeLower: includeLower,
        upper: upper,
        includeUpper: includeUpper,
      ));
    });
  }

  QueryBuilder<TaxRemittance, TaxRemittance, QAfterFilterCondition>
      branchIdEqualTo(
    String value, {
    bool caseSensitive = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.equalTo(
        property: r'branchId',
        value: value,
        caseSensitive: caseSensitive,
      ));
    });
  }

  QueryBuilder<TaxRemittance, TaxRemittance, QAfterFilterCondition>
      branchIdGreaterThan(
    String value, {
    bool include = false,
    bool caseSensitive = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.greaterThan(
        include: include,
        property: r'branchId',
        value: value,
        caseSensitive: caseSensitive,
      ));
    });
  }

  QueryBuilder<TaxRemittance, TaxRemittance, QAfterFilterCondition>
      branchIdLessThan(
    String value, {
    bool include = false,
    bool caseSensitive = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.lessThan(
        include: include,
        property: r'branchId',
        value: value,
        caseSensitive: caseSensitive,
      ));
    });
  }

  QueryBuilder<TaxRemittance, TaxRemittance, QAfterFilterCondition>
      branchIdBetween(
    String lower,
    String upper, {
    bool includeLower = true,
    bool includeUpper = true,
    bool caseSensitive = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.between(
        property: r'branchId',
        lower: lower,
        includeLower: includeLower,
        upper: upper,
        includeUpper: includeUpper,
        caseSensitive: caseSensitive,
      ));
    });
  }

  QueryBuilder<TaxRemittance, TaxRemittance, QAfterFilterCondition>
      branchIdStartsWith(
    String value, {
    bool caseSensitive = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.startsWith(
        property: r'branchId',
        value: value,
        caseSensitive: caseSensitive,
      ));
    });
  }

  QueryBuilder<TaxRemittance, TaxRemittance, QAfterFilterCondition>
      branchIdEndsWith(
    String value, {
    bool caseSensitive = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.endsWith(
        property: r'branchId',
        value: value,
        caseSensitive: caseSensitive,
      ));
    });
  }

  QueryBuilder<TaxRemittance, TaxRemittance, QAfterFilterCondition>
      branchIdContains(String value, {bool caseSensitive = true}) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.contains(
        property: r'branchId',
        value: value,
        caseSensitive: caseSensitive,
      ));
    });
  }

  QueryBuilder<TaxRemittance, TaxRemittance, QAfterFilterCondition>
      branchIdMatches(String pattern, {bool caseSensitive = true}) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.matches(
        property: r'branchId',
        wildcard: pattern,
        caseSensitive: caseSensitive,
      ));
    });
  }

  QueryBuilder<TaxRemittance, TaxRemittance, QAfterFilterCondition>
      branchIdIsEmpty() {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.equalTo(
        property: r'branchId',
        value: '',
      ));
    });
  }

  QueryBuilder<TaxRemittance, TaxRemittance, QAfterFilterCondition>
      branchIdIsNotEmpty() {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.greaterThan(
        property: r'branchId',
        value: '',
      ));
    });
  }

  QueryBuilder<TaxRemittance, TaxRemittance, QAfterFilterCondition> dateEqualTo(
      DateTime value) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.equalTo(
        property: r'date',
        value: value,
      ));
    });
  }

  QueryBuilder<TaxRemittance, TaxRemittance, QAfterFilterCondition>
      dateGreaterThan(
    DateTime value, {
    bool include = false,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.greaterThan(
        include: include,
        property: r'date',
        value: value,
      ));
    });
  }

  QueryBuilder<TaxRemittance, TaxRemittance, QAfterFilterCondition>
      dateLessThan(
    DateTime value, {
    bool include = false,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.lessThan(
        include: include,
        property: r'date',
        value: value,
      ));
    });
  }

  QueryBuilder<TaxRemittance, TaxRemittance, QAfterFilterCondition> dateBetween(
    DateTime lower,
    DateTime upper, {
    bool includeLower = true,
    bool includeUpper = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.between(
        property: r'date',
        lower: lower,
        includeLower: includeLower,
        upper: upper,
        includeUpper: includeUpper,
      ));
    });
  }

  QueryBuilder<TaxRemittance, TaxRemittance, QAfterFilterCondition>
      federalEqualTo(bool value) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.equalTo(
        property: r'federal',
        value: value,
      ));
    });
  }

  QueryBuilder<TaxRemittance, TaxRemittance, QAfterFilterCondition> idEqualTo(
      Id value) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.equalTo(
        property: r'id',
        value: value,
      ));
    });
  }

  QueryBuilder<TaxRemittance, TaxRemittance, QAfterFilterCondition>
      idGreaterThan(
    Id value, {
    bool include = false,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.greaterThan(
        include: include,
        property: r'id',
        value: value,
      ));
    });
  }

  QueryBuilder<TaxRemittance, TaxRemittance, QAfterFilterCondition> idLessThan(
    Id value, {
    bool include = false,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.lessThan(
        include: include,
        property: r'id',
        value: value,
      ));
    });
  }

  QueryBuilder<TaxRemittance, TaxRemittance, QAfterFilterCondition> idBetween(
    Id lower,
    Id upper, {
    bool includeLower = true,
    bool includeUpper = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.between(
        property: r'id',
        lower: lower,
        includeLower: includeLower,
        upper: upper,
        includeUpper: includeUpper,
      ));
    });
  }

  QueryBuilder<TaxRemittance, TaxRemittance, QAfterFilterCondition>
      referenceEqualTo(
    String value, {
    bool caseSensitive = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.equalTo(
        property: r'reference',
        value: value,
        caseSensitive: caseSensitive,
      ));
    });
  }

  QueryBuilder<TaxRemittance, TaxRemittance, QAfterFilterCondition>
      referenceGreaterThan(
    String value, {
    bool include = false,
    bool caseSensitive = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.greaterThan(
        include: include,
        property: r'reference',
        value: value,
        caseSensitive: caseSensitive,
      ));
    });
  }

  QueryBuilder<TaxRemittance, TaxRemittance, QAfterFilterCondition>
      referenceLessThan(
    String value, {
    bool include = false,
    bool caseSensitive = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.lessThan(
        include: include,
        property: r'reference',
        value: value,
        caseSensitive: caseSensitive,
      ));
    });
  }

  QueryBuilder<TaxRemittance, TaxRemittance, QAfterFilterCondition>
      referenceBetween(
    String lower,
    String upper, {
    bool includeLower = true,
    bool includeUpper = true,
    bool caseSensitive = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.between(
        property: r'reference',
        lower: lower,
        includeLower: includeLower,
        upper: upper,
        includeUpper: includeUpper,
        caseSensitive: caseSensitive,
      ));
    });
  }

  QueryBuilder<TaxRemittance, TaxRemittance, QAfterFilterCondition>
      referenceStartsWith(
    String value, {
    bool caseSensitive = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.startsWith(
        property: r'reference',
        value: value,
        caseSensitive: caseSensitive,
      ));
    });
  }

  QueryBuilder<TaxRemittance, TaxRemittance, QAfterFilterCondition>
      referenceEndsWith(
    String value, {
    bool caseSensitive = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.endsWith(
        property: r'reference',
        value: value,
        caseSensitive: caseSensitive,
      ));
    });
  }

  QueryBuilder<TaxRemittance, TaxRemittance, QAfterFilterCondition>
      referenceContains(String value, {bool caseSensitive = true}) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.contains(
        property: r'reference',
        value: value,
        caseSensitive: caseSensitive,
      ));
    });
  }

  QueryBuilder<TaxRemittance, TaxRemittance, QAfterFilterCondition>
      referenceMatches(String pattern, {bool caseSensitive = true}) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.matches(
        property: r'reference',
        wildcard: pattern,
        caseSensitive: caseSensitive,
      ));
    });
  }

  QueryBuilder<TaxRemittance, TaxRemittance, QAfterFilterCondition>
      referenceIsEmpty() {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.equalTo(
        property: r'reference',
        value: '',
      ));
    });
  }

  QueryBuilder<TaxRemittance, TaxRemittance, QAfterFilterCondition>
      referenceIsNotEmpty() {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.greaterThan(
        property: r'reference',
        value: '',
      ));
    });
  }

  QueryBuilder<TaxRemittance, TaxRemittance, QAfterFilterCondition> uidEqualTo(
    String value, {
    bool caseSensitive = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.equalTo(
        property: r'uid',
        value: value,
        caseSensitive: caseSensitive,
      ));
    });
  }

  QueryBuilder<TaxRemittance, TaxRemittance, QAfterFilterCondition>
      uidGreaterThan(
    String value, {
    bool include = false,
    bool caseSensitive = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.greaterThan(
        include: include,
        property: r'uid',
        value: value,
        caseSensitive: caseSensitive,
      ));
    });
  }

  QueryBuilder<TaxRemittance, TaxRemittance, QAfterFilterCondition> uidLessThan(
    String value, {
    bool include = false,
    bool caseSensitive = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.lessThan(
        include: include,
        property: r'uid',
        value: value,
        caseSensitive: caseSensitive,
      ));
    });
  }

  QueryBuilder<TaxRemittance, TaxRemittance, QAfterFilterCondition> uidBetween(
    String lower,
    String upper, {
    bool includeLower = true,
    bool includeUpper = true,
    bool caseSensitive = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.between(
        property: r'uid',
        lower: lower,
        includeLower: includeLower,
        upper: upper,
        includeUpper: includeUpper,
        caseSensitive: caseSensitive,
      ));
    });
  }

  QueryBuilder<TaxRemittance, TaxRemittance, QAfterFilterCondition>
      uidStartsWith(
    String value, {
    bool caseSensitive = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.startsWith(
        property: r'uid',
        value: value,
        caseSensitive: caseSensitive,
      ));
    });
  }

  QueryBuilder<TaxRemittance, TaxRemittance, QAfterFilterCondition> uidEndsWith(
    String value, {
    bool caseSensitive = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.endsWith(
        property: r'uid',
        value: value,
        caseSensitive: caseSensitive,
      ));
    });
  }

  QueryBuilder<TaxRemittance, TaxRemittance, QAfterFilterCondition> uidContains(
      String value,
      {bool caseSensitive = true}) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.contains(
        property: r'uid',
        value: value,
        caseSensitive: caseSensitive,
      ));
    });
  }

  QueryBuilder<TaxRemittance, TaxRemittance, QAfterFilterCondition> uidMatches(
      String pattern,
      {bool caseSensitive = true}) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.matches(
        property: r'uid',
        wildcard: pattern,
        caseSensitive: caseSensitive,
      ));
    });
  }

  QueryBuilder<TaxRemittance, TaxRemittance, QAfterFilterCondition>
      uidIsEmpty() {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.equalTo(
        property: r'uid',
        value: '',
      ));
    });
  }

  QueryBuilder<TaxRemittance, TaxRemittance, QAfterFilterCondition>
      uidIsNotEmpty() {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.greaterThan(
        property: r'uid',
        value: '',
      ));
    });
  }
}

extension TaxRemittanceQueryObject
    on QueryBuilder<TaxRemittance, TaxRemittance, QFilterCondition> {}

extension TaxRemittanceQueryLinks
    on QueryBuilder<TaxRemittance, TaxRemittance, QFilterCondition> {}

extension TaxRemittanceQuerySortBy
    on QueryBuilder<TaxRemittance, TaxRemittance, QSortBy> {
  QueryBuilder<TaxRemittance, TaxRemittance, QAfterSortBy> sortByAmountPaisa() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'amountPaisa', Sort.asc);
    });
  }

  QueryBuilder<TaxRemittance, TaxRemittance, QAfterSortBy>
      sortByAmountPaisaDesc() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'amountPaisa', Sort.desc);
    });
  }

  QueryBuilder<TaxRemittance, TaxRemittance, QAfterSortBy> sortByBranchId() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'branchId', Sort.asc);
    });
  }

  QueryBuilder<TaxRemittance, TaxRemittance, QAfterSortBy>
      sortByBranchIdDesc() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'branchId', Sort.desc);
    });
  }

  QueryBuilder<TaxRemittance, TaxRemittance, QAfterSortBy> sortByDate() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'date', Sort.asc);
    });
  }

  QueryBuilder<TaxRemittance, TaxRemittance, QAfterSortBy> sortByDateDesc() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'date', Sort.desc);
    });
  }

  QueryBuilder<TaxRemittance, TaxRemittance, QAfterSortBy> sortByFederal() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'federal', Sort.asc);
    });
  }

  QueryBuilder<TaxRemittance, TaxRemittance, QAfterSortBy> sortByFederalDesc() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'federal', Sort.desc);
    });
  }

  QueryBuilder<TaxRemittance, TaxRemittance, QAfterSortBy> sortByReference() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'reference', Sort.asc);
    });
  }

  QueryBuilder<TaxRemittance, TaxRemittance, QAfterSortBy>
      sortByReferenceDesc() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'reference', Sort.desc);
    });
  }

  QueryBuilder<TaxRemittance, TaxRemittance, QAfterSortBy> sortByUid() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'uid', Sort.asc);
    });
  }

  QueryBuilder<TaxRemittance, TaxRemittance, QAfterSortBy> sortByUidDesc() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'uid', Sort.desc);
    });
  }
}

extension TaxRemittanceQuerySortThenBy
    on QueryBuilder<TaxRemittance, TaxRemittance, QSortThenBy> {
  QueryBuilder<TaxRemittance, TaxRemittance, QAfterSortBy> thenByAmountPaisa() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'amountPaisa', Sort.asc);
    });
  }

  QueryBuilder<TaxRemittance, TaxRemittance, QAfterSortBy>
      thenByAmountPaisaDesc() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'amountPaisa', Sort.desc);
    });
  }

  QueryBuilder<TaxRemittance, TaxRemittance, QAfterSortBy> thenByBranchId() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'branchId', Sort.asc);
    });
  }

  QueryBuilder<TaxRemittance, TaxRemittance, QAfterSortBy>
      thenByBranchIdDesc() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'branchId', Sort.desc);
    });
  }

  QueryBuilder<TaxRemittance, TaxRemittance, QAfterSortBy> thenByDate() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'date', Sort.asc);
    });
  }

  QueryBuilder<TaxRemittance, TaxRemittance, QAfterSortBy> thenByDateDesc() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'date', Sort.desc);
    });
  }

  QueryBuilder<TaxRemittance, TaxRemittance, QAfterSortBy> thenByFederal() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'federal', Sort.asc);
    });
  }

  QueryBuilder<TaxRemittance, TaxRemittance, QAfterSortBy> thenByFederalDesc() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'federal', Sort.desc);
    });
  }

  QueryBuilder<TaxRemittance, TaxRemittance, QAfterSortBy> thenById() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'id', Sort.asc);
    });
  }

  QueryBuilder<TaxRemittance, TaxRemittance, QAfterSortBy> thenByIdDesc() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'id', Sort.desc);
    });
  }

  QueryBuilder<TaxRemittance, TaxRemittance, QAfterSortBy> thenByReference() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'reference', Sort.asc);
    });
  }

  QueryBuilder<TaxRemittance, TaxRemittance, QAfterSortBy>
      thenByReferenceDesc() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'reference', Sort.desc);
    });
  }

  QueryBuilder<TaxRemittance, TaxRemittance, QAfterSortBy> thenByUid() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'uid', Sort.asc);
    });
  }

  QueryBuilder<TaxRemittance, TaxRemittance, QAfterSortBy> thenByUidDesc() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'uid', Sort.desc);
    });
  }
}

extension TaxRemittanceQueryWhereDistinct
    on QueryBuilder<TaxRemittance, TaxRemittance, QDistinct> {
  QueryBuilder<TaxRemittance, TaxRemittance, QDistinct>
      distinctByAmountPaisa() {
    return QueryBuilder.apply(this, (query) {
      return query.addDistinctBy(r'amountPaisa');
    });
  }

  QueryBuilder<TaxRemittance, TaxRemittance, QDistinct> distinctByBranchId(
      {bool caseSensitive = true}) {
    return QueryBuilder.apply(this, (query) {
      return query.addDistinctBy(r'branchId', caseSensitive: caseSensitive);
    });
  }

  QueryBuilder<TaxRemittance, TaxRemittance, QDistinct> distinctByDate() {
    return QueryBuilder.apply(this, (query) {
      return query.addDistinctBy(r'date');
    });
  }

  QueryBuilder<TaxRemittance, TaxRemittance, QDistinct> distinctByFederal() {
    return QueryBuilder.apply(this, (query) {
      return query.addDistinctBy(r'federal');
    });
  }

  QueryBuilder<TaxRemittance, TaxRemittance, QDistinct> distinctByReference(
      {bool caseSensitive = true}) {
    return QueryBuilder.apply(this, (query) {
      return query.addDistinctBy(r'reference', caseSensitive: caseSensitive);
    });
  }

  QueryBuilder<TaxRemittance, TaxRemittance, QDistinct> distinctByUid(
      {bool caseSensitive = true}) {
    return QueryBuilder.apply(this, (query) {
      return query.addDistinctBy(r'uid', caseSensitive: caseSensitive);
    });
  }
}

extension TaxRemittanceQueryProperty
    on QueryBuilder<TaxRemittance, TaxRemittance, QQueryProperty> {
  QueryBuilder<TaxRemittance, int, QQueryOperations> idProperty() {
    return QueryBuilder.apply(this, (query) {
      return query.addPropertyName(r'id');
    });
  }

  QueryBuilder<TaxRemittance, int, QQueryOperations> amountPaisaProperty() {
    return QueryBuilder.apply(this, (query) {
      return query.addPropertyName(r'amountPaisa');
    });
  }

  QueryBuilder<TaxRemittance, String, QQueryOperations> branchIdProperty() {
    return QueryBuilder.apply(this, (query) {
      return query.addPropertyName(r'branchId');
    });
  }

  QueryBuilder<TaxRemittance, DateTime, QQueryOperations> dateProperty() {
    return QueryBuilder.apply(this, (query) {
      return query.addPropertyName(r'date');
    });
  }

  QueryBuilder<TaxRemittance, bool, QQueryOperations> federalProperty() {
    return QueryBuilder.apply(this, (query) {
      return query.addPropertyName(r'federal');
    });
  }

  QueryBuilder<TaxRemittance, String, QQueryOperations> referenceProperty() {
    return QueryBuilder.apply(this, (query) {
      return query.addPropertyName(r'reference');
    });
  }

  QueryBuilder<TaxRemittance, String, QQueryOperations> uidProperty() {
    return QueryBuilder.apply(this, (query) {
      return query.addPropertyName(r'uid');
    });
  }
}

// **************************************************************************
// IsarEmbeddedGenerator
// **************************************************************************

// coverage:ignore-file
// ignore_for_file: duplicate_ignore, non_constant_identifier_names, constant_identifier_names, invalid_use_of_protected_member, unnecessary_cast, prefer_const_constructors, lines_longer_than_80_chars, require_trailing_commas, inference_failure_on_function_invocation, unnecessary_parenthesis, unnecessary_raw_strings, unnecessary_null_checks, join_return_with_assignment, prefer_final_locals, avoid_js_rounded_ints, avoid_positional_boolean_parameters, always_specify_types, experimental_member_use

const TaxRuleSchema = Schema(
  name: r'TaxRule',
  id: 895527026333709800,
  properties: {
    r'bikes': PropertySchema(
      id: 0,
      name: r'bikes',
      type: IsarType.byte,
      enumMap: _TaxRulebikesEnumValueMap,
    ),
    r'enabled': PropertySchema(
      id: 1,
      name: r'enabled',
      type: IsarType.bool,
    ),
    r'federal': PropertySchema(
      id: 2,
      name: r'federal',
      type: IsarType.bool,
    ),
    r'fixed': PropertySchema(
      id: 3,
      name: r'fixed',
      type: IsarType.bool,
    ),
    r'key': PropertySchema(
      id: 4,
      name: r'key',
      type: IsarType.string,
    ),
    r'name': PropertySchema(
      id: 5,
      name: r'name',
      type: IsarType.string,
    ),
    r'sales': PropertySchema(
      id: 6,
      name: r'sales',
      type: IsarType.byte,
      enumMap: _TaxRulesalesEnumValueMap,
    ),
    r'value': PropertySchema(
      id: 7,
      name: r'value',
      type: IsarType.long,
    ),
    r'verified': PropertySchema(
      id: 8,
      name: r'verified',
      type: IsarType.bool,
    )
  },
  estimateSize: _taxRuleEstimateSize,
  serialize: _taxRuleSerialize,
  deserialize: _taxRuleDeserialize,
  deserializeProp: _taxRuleDeserializeProp,
);

int _taxRuleEstimateSize(
  TaxRule object,
  List<int> offsets,
  Map<Type, List<int>> allOffsets,
) {
  var bytesCount = offsets.last;
  bytesCount += 3 + object.key.length * 3;
  bytesCount += 3 + object.name.length * 3;
  return bytesCount;
}

void _taxRuleSerialize(
  TaxRule object,
  IsarWriter writer,
  List<int> offsets,
  Map<Type, List<int>> allOffsets,
) {
  writer.writeByte(offsets[0], object.bikes.index);
  writer.writeBool(offsets[1], object.enabled);
  writer.writeBool(offsets[2], object.federal);
  writer.writeBool(offsets[3], object.fixed);
  writer.writeString(offsets[4], object.key);
  writer.writeString(offsets[5], object.name);
  writer.writeByte(offsets[6], object.sales.index);
  writer.writeLong(offsets[7], object.value);
  writer.writeBool(offsets[8], object.verified);
}

TaxRule _taxRuleDeserialize(
  Id id,
  IsarReader reader,
  List<int> offsets,
  Map<Type, List<int>> allOffsets,
) {
  final object = TaxRule();
  object.bikes = _TaxRulebikesValueEnumMap[reader.readByteOrNull(offsets[0])] ??
      TaxScope.all;
  object.enabled = reader.readBool(offsets[1]);
  object.federal = reader.readBool(offsets[2]);
  object.fixed = reader.readBool(offsets[3]);
  object.key = reader.readString(offsets[4]);
  object.name = reader.readString(offsets[5]);
  object.sales = _TaxRulesalesValueEnumMap[reader.readByteOrNull(offsets[6])] ??
      TaxScope.all;
  object.value = reader.readLong(offsets[7]);
  object.verified = reader.readBool(offsets[8]);
  return object;
}

P _taxRuleDeserializeProp<P>(
  IsarReader reader,
  int propertyId,
  int offset,
  Map<Type, List<int>> allOffsets,
) {
  switch (propertyId) {
    case 0:
      return (_TaxRulebikesValueEnumMap[reader.readByteOrNull(offset)] ??
          TaxScope.all) as P;
    case 1:
      return (reader.readBool(offset)) as P;
    case 2:
      return (reader.readBool(offset)) as P;
    case 3:
      return (reader.readBool(offset)) as P;
    case 4:
      return (reader.readString(offset)) as P;
    case 5:
      return (reader.readString(offset)) as P;
    case 6:
      return (_TaxRulesalesValueEnumMap[reader.readByteOrNull(offset)] ??
          TaxScope.all) as P;
    case 7:
      return (reader.readLong(offset)) as P;
    case 8:
      return (reader.readBool(offset)) as P;
    default:
      throw IsarError('Unknown property with id $propertyId');
  }
}

const _TaxRulebikesEnumValueMap = {
  'all': 0,
  'first': 1,
  'second': 2,
};
const _TaxRulebikesValueEnumMap = {
  0: TaxScope.all,
  1: TaxScope.first,
  2: TaxScope.second,
};
const _TaxRulesalesEnumValueMap = {
  'all': 0,
  'first': 1,
  'second': 2,
};
const _TaxRulesalesValueEnumMap = {
  0: TaxScope.all,
  1: TaxScope.first,
  2: TaxScope.second,
};

extension TaxRuleQueryFilter
    on QueryBuilder<TaxRule, TaxRule, QFilterCondition> {
  QueryBuilder<TaxRule, TaxRule, QAfterFilterCondition> bikesEqualTo(
      TaxScope value) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.equalTo(
        property: r'bikes',
        value: value,
      ));
    });
  }

  QueryBuilder<TaxRule, TaxRule, QAfterFilterCondition> bikesGreaterThan(
    TaxScope value, {
    bool include = false,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.greaterThan(
        include: include,
        property: r'bikes',
        value: value,
      ));
    });
  }

  QueryBuilder<TaxRule, TaxRule, QAfterFilterCondition> bikesLessThan(
    TaxScope value, {
    bool include = false,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.lessThan(
        include: include,
        property: r'bikes',
        value: value,
      ));
    });
  }

  QueryBuilder<TaxRule, TaxRule, QAfterFilterCondition> bikesBetween(
    TaxScope lower,
    TaxScope upper, {
    bool includeLower = true,
    bool includeUpper = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.between(
        property: r'bikes',
        lower: lower,
        includeLower: includeLower,
        upper: upper,
        includeUpper: includeUpper,
      ));
    });
  }

  QueryBuilder<TaxRule, TaxRule, QAfterFilterCondition> enabledEqualTo(
      bool value) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.equalTo(
        property: r'enabled',
        value: value,
      ));
    });
  }

  QueryBuilder<TaxRule, TaxRule, QAfterFilterCondition> federalEqualTo(
      bool value) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.equalTo(
        property: r'federal',
        value: value,
      ));
    });
  }

  QueryBuilder<TaxRule, TaxRule, QAfterFilterCondition> fixedEqualTo(
      bool value) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.equalTo(
        property: r'fixed',
        value: value,
      ));
    });
  }

  QueryBuilder<TaxRule, TaxRule, QAfterFilterCondition> keyEqualTo(
    String value, {
    bool caseSensitive = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.equalTo(
        property: r'key',
        value: value,
        caseSensitive: caseSensitive,
      ));
    });
  }

  QueryBuilder<TaxRule, TaxRule, QAfterFilterCondition> keyGreaterThan(
    String value, {
    bool include = false,
    bool caseSensitive = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.greaterThan(
        include: include,
        property: r'key',
        value: value,
        caseSensitive: caseSensitive,
      ));
    });
  }

  QueryBuilder<TaxRule, TaxRule, QAfterFilterCondition> keyLessThan(
    String value, {
    bool include = false,
    bool caseSensitive = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.lessThan(
        include: include,
        property: r'key',
        value: value,
        caseSensitive: caseSensitive,
      ));
    });
  }

  QueryBuilder<TaxRule, TaxRule, QAfterFilterCondition> keyBetween(
    String lower,
    String upper, {
    bool includeLower = true,
    bool includeUpper = true,
    bool caseSensitive = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.between(
        property: r'key',
        lower: lower,
        includeLower: includeLower,
        upper: upper,
        includeUpper: includeUpper,
        caseSensitive: caseSensitive,
      ));
    });
  }

  QueryBuilder<TaxRule, TaxRule, QAfterFilterCondition> keyStartsWith(
    String value, {
    bool caseSensitive = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.startsWith(
        property: r'key',
        value: value,
        caseSensitive: caseSensitive,
      ));
    });
  }

  QueryBuilder<TaxRule, TaxRule, QAfterFilterCondition> keyEndsWith(
    String value, {
    bool caseSensitive = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.endsWith(
        property: r'key',
        value: value,
        caseSensitive: caseSensitive,
      ));
    });
  }

  QueryBuilder<TaxRule, TaxRule, QAfterFilterCondition> keyContains(
      String value,
      {bool caseSensitive = true}) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.contains(
        property: r'key',
        value: value,
        caseSensitive: caseSensitive,
      ));
    });
  }

  QueryBuilder<TaxRule, TaxRule, QAfterFilterCondition> keyMatches(
      String pattern,
      {bool caseSensitive = true}) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.matches(
        property: r'key',
        wildcard: pattern,
        caseSensitive: caseSensitive,
      ));
    });
  }

  QueryBuilder<TaxRule, TaxRule, QAfterFilterCondition> keyIsEmpty() {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.equalTo(
        property: r'key',
        value: '',
      ));
    });
  }

  QueryBuilder<TaxRule, TaxRule, QAfterFilterCondition> keyIsNotEmpty() {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.greaterThan(
        property: r'key',
        value: '',
      ));
    });
  }

  QueryBuilder<TaxRule, TaxRule, QAfterFilterCondition> nameEqualTo(
    String value, {
    bool caseSensitive = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.equalTo(
        property: r'name',
        value: value,
        caseSensitive: caseSensitive,
      ));
    });
  }

  QueryBuilder<TaxRule, TaxRule, QAfterFilterCondition> nameGreaterThan(
    String value, {
    bool include = false,
    bool caseSensitive = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.greaterThan(
        include: include,
        property: r'name',
        value: value,
        caseSensitive: caseSensitive,
      ));
    });
  }

  QueryBuilder<TaxRule, TaxRule, QAfterFilterCondition> nameLessThan(
    String value, {
    bool include = false,
    bool caseSensitive = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.lessThan(
        include: include,
        property: r'name',
        value: value,
        caseSensitive: caseSensitive,
      ));
    });
  }

  QueryBuilder<TaxRule, TaxRule, QAfterFilterCondition> nameBetween(
    String lower,
    String upper, {
    bool includeLower = true,
    bool includeUpper = true,
    bool caseSensitive = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.between(
        property: r'name',
        lower: lower,
        includeLower: includeLower,
        upper: upper,
        includeUpper: includeUpper,
        caseSensitive: caseSensitive,
      ));
    });
  }

  QueryBuilder<TaxRule, TaxRule, QAfterFilterCondition> nameStartsWith(
    String value, {
    bool caseSensitive = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.startsWith(
        property: r'name',
        value: value,
        caseSensitive: caseSensitive,
      ));
    });
  }

  QueryBuilder<TaxRule, TaxRule, QAfterFilterCondition> nameEndsWith(
    String value, {
    bool caseSensitive = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.endsWith(
        property: r'name',
        value: value,
        caseSensitive: caseSensitive,
      ));
    });
  }

  QueryBuilder<TaxRule, TaxRule, QAfterFilterCondition> nameContains(
      String value,
      {bool caseSensitive = true}) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.contains(
        property: r'name',
        value: value,
        caseSensitive: caseSensitive,
      ));
    });
  }

  QueryBuilder<TaxRule, TaxRule, QAfterFilterCondition> nameMatches(
      String pattern,
      {bool caseSensitive = true}) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.matches(
        property: r'name',
        wildcard: pattern,
        caseSensitive: caseSensitive,
      ));
    });
  }

  QueryBuilder<TaxRule, TaxRule, QAfterFilterCondition> nameIsEmpty() {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.equalTo(
        property: r'name',
        value: '',
      ));
    });
  }

  QueryBuilder<TaxRule, TaxRule, QAfterFilterCondition> nameIsNotEmpty() {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.greaterThan(
        property: r'name',
        value: '',
      ));
    });
  }

  QueryBuilder<TaxRule, TaxRule, QAfterFilterCondition> salesEqualTo(
      TaxScope value) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.equalTo(
        property: r'sales',
        value: value,
      ));
    });
  }

  QueryBuilder<TaxRule, TaxRule, QAfterFilterCondition> salesGreaterThan(
    TaxScope value, {
    bool include = false,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.greaterThan(
        include: include,
        property: r'sales',
        value: value,
      ));
    });
  }

  QueryBuilder<TaxRule, TaxRule, QAfterFilterCondition> salesLessThan(
    TaxScope value, {
    bool include = false,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.lessThan(
        include: include,
        property: r'sales',
        value: value,
      ));
    });
  }

  QueryBuilder<TaxRule, TaxRule, QAfterFilterCondition> salesBetween(
    TaxScope lower,
    TaxScope upper, {
    bool includeLower = true,
    bool includeUpper = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.between(
        property: r'sales',
        lower: lower,
        includeLower: includeLower,
        upper: upper,
        includeUpper: includeUpper,
      ));
    });
  }

  QueryBuilder<TaxRule, TaxRule, QAfterFilterCondition> valueEqualTo(
      int value) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.equalTo(
        property: r'value',
        value: value,
      ));
    });
  }

  QueryBuilder<TaxRule, TaxRule, QAfterFilterCondition> valueGreaterThan(
    int value, {
    bool include = false,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.greaterThan(
        include: include,
        property: r'value',
        value: value,
      ));
    });
  }

  QueryBuilder<TaxRule, TaxRule, QAfterFilterCondition> valueLessThan(
    int value, {
    bool include = false,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.lessThan(
        include: include,
        property: r'value',
        value: value,
      ));
    });
  }

  QueryBuilder<TaxRule, TaxRule, QAfterFilterCondition> valueBetween(
    int lower,
    int upper, {
    bool includeLower = true,
    bool includeUpper = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.between(
        property: r'value',
        lower: lower,
        includeLower: includeLower,
        upper: upper,
        includeUpper: includeUpper,
      ));
    });
  }

  QueryBuilder<TaxRule, TaxRule, QAfterFilterCondition> verifiedEqualTo(
      bool value) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.equalTo(
        property: r'verified',
        value: value,
      ));
    });
  }
}

extension TaxRuleQueryObject
    on QueryBuilder<TaxRule, TaxRule, QFilterCondition> {}

// coverage:ignore-file
// ignore_for_file: duplicate_ignore, non_constant_identifier_names, constant_identifier_names, invalid_use_of_protected_member, unnecessary_cast, prefer_const_constructors, lines_longer_than_80_chars, require_trailing_commas, inference_failure_on_function_invocation, unnecessary_parenthesis, unnecessary_raw_strings, unnecessary_null_checks, join_return_with_assignment, prefer_final_locals, avoid_js_rounded_ints, avoid_positional_boolean_parameters, always_specify_types, experimental_member_use

const SaleTaxLineSchema = Schema(
  name: r'SaleTaxLine',
  id: 5620853533111091591,
  properties: {
    r'amountPaisa': PropertySchema(
      id: 0,
      name: r'amountPaisa',
      type: IsarType.long,
    ),
    r'basePaisa': PropertySchema(
      id: 1,
      name: r'basePaisa',
      type: IsarType.long,
    ),
    r'federal': PropertySchema(
      id: 2,
      name: r'federal',
      type: IsarType.bool,
    ),
    r'fixed': PropertySchema(
      id: 3,
      name: r'fixed',
      type: IsarType.bool,
    ),
    r'name': PropertySchema(
      id: 4,
      name: r'name',
      type: IsarType.string,
    ),
    r'rateOrAmount': PropertySchema(
      id: 5,
      name: r'rateOrAmount',
      type: IsarType.long,
    ),
    r'reference': PropertySchema(
      id: 6,
      name: r'reference',
      type: IsarType.string,
    ),
    r'ruleKey': PropertySchema(
      id: 7,
      name: r'ruleKey',
      type: IsarType.string,
    )
  },
  estimateSize: _saleTaxLineEstimateSize,
  serialize: _saleTaxLineSerialize,
  deserialize: _saleTaxLineDeserialize,
  deserializeProp: _saleTaxLineDeserializeProp,
);

int _saleTaxLineEstimateSize(
  SaleTaxLine object,
  List<int> offsets,
  Map<Type, List<int>> allOffsets,
) {
  var bytesCount = offsets.last;
  bytesCount += 3 + object.name.length * 3;
  {
    final value = object.reference;
    if (value != null) {
      bytesCount += 3 + value.length * 3;
    }
  }
  bytesCount += 3 + object.ruleKey.length * 3;
  return bytesCount;
}

void _saleTaxLineSerialize(
  SaleTaxLine object,
  IsarWriter writer,
  List<int> offsets,
  Map<Type, List<int>> allOffsets,
) {
  writer.writeLong(offsets[0], object.amountPaisa);
  writer.writeLong(offsets[1], object.basePaisa);
  writer.writeBool(offsets[2], object.federal);
  writer.writeBool(offsets[3], object.fixed);
  writer.writeString(offsets[4], object.name);
  writer.writeLong(offsets[5], object.rateOrAmount);
  writer.writeString(offsets[6], object.reference);
  writer.writeString(offsets[7], object.ruleKey);
}

SaleTaxLine _saleTaxLineDeserialize(
  Id id,
  IsarReader reader,
  List<int> offsets,
  Map<Type, List<int>> allOffsets,
) {
  final object = SaleTaxLine();
  object.amountPaisa = reader.readLong(offsets[0]);
  object.basePaisa = reader.readLong(offsets[1]);
  object.federal = reader.readBool(offsets[2]);
  object.fixed = reader.readBool(offsets[3]);
  object.name = reader.readString(offsets[4]);
  object.rateOrAmount = reader.readLong(offsets[5]);
  object.reference = reader.readStringOrNull(offsets[6]);
  object.ruleKey = reader.readString(offsets[7]);
  return object;
}

P _saleTaxLineDeserializeProp<P>(
  IsarReader reader,
  int propertyId,
  int offset,
  Map<Type, List<int>> allOffsets,
) {
  switch (propertyId) {
    case 0:
      return (reader.readLong(offset)) as P;
    case 1:
      return (reader.readLong(offset)) as P;
    case 2:
      return (reader.readBool(offset)) as P;
    case 3:
      return (reader.readBool(offset)) as P;
    case 4:
      return (reader.readString(offset)) as P;
    case 5:
      return (reader.readLong(offset)) as P;
    case 6:
      return (reader.readStringOrNull(offset)) as P;
    case 7:
      return (reader.readString(offset)) as P;
    default:
      throw IsarError('Unknown property with id $propertyId');
  }
}

extension SaleTaxLineQueryFilter
    on QueryBuilder<SaleTaxLine, SaleTaxLine, QFilterCondition> {
  QueryBuilder<SaleTaxLine, SaleTaxLine, QAfterFilterCondition>
      amountPaisaEqualTo(int value) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.equalTo(
        property: r'amountPaisa',
        value: value,
      ));
    });
  }

  QueryBuilder<SaleTaxLine, SaleTaxLine, QAfterFilterCondition>
      amountPaisaGreaterThan(
    int value, {
    bool include = false,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.greaterThan(
        include: include,
        property: r'amountPaisa',
        value: value,
      ));
    });
  }

  QueryBuilder<SaleTaxLine, SaleTaxLine, QAfterFilterCondition>
      amountPaisaLessThan(
    int value, {
    bool include = false,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.lessThan(
        include: include,
        property: r'amountPaisa',
        value: value,
      ));
    });
  }

  QueryBuilder<SaleTaxLine, SaleTaxLine, QAfterFilterCondition>
      amountPaisaBetween(
    int lower,
    int upper, {
    bool includeLower = true,
    bool includeUpper = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.between(
        property: r'amountPaisa',
        lower: lower,
        includeLower: includeLower,
        upper: upper,
        includeUpper: includeUpper,
      ));
    });
  }

  QueryBuilder<SaleTaxLine, SaleTaxLine, QAfterFilterCondition>
      basePaisaEqualTo(int value) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.equalTo(
        property: r'basePaisa',
        value: value,
      ));
    });
  }

  QueryBuilder<SaleTaxLine, SaleTaxLine, QAfterFilterCondition>
      basePaisaGreaterThan(
    int value, {
    bool include = false,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.greaterThan(
        include: include,
        property: r'basePaisa',
        value: value,
      ));
    });
  }

  QueryBuilder<SaleTaxLine, SaleTaxLine, QAfterFilterCondition>
      basePaisaLessThan(
    int value, {
    bool include = false,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.lessThan(
        include: include,
        property: r'basePaisa',
        value: value,
      ));
    });
  }

  QueryBuilder<SaleTaxLine, SaleTaxLine, QAfterFilterCondition>
      basePaisaBetween(
    int lower,
    int upper, {
    bool includeLower = true,
    bool includeUpper = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.between(
        property: r'basePaisa',
        lower: lower,
        includeLower: includeLower,
        upper: upper,
        includeUpper: includeUpper,
      ));
    });
  }

  QueryBuilder<SaleTaxLine, SaleTaxLine, QAfterFilterCondition> federalEqualTo(
      bool value) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.equalTo(
        property: r'federal',
        value: value,
      ));
    });
  }

  QueryBuilder<SaleTaxLine, SaleTaxLine, QAfterFilterCondition> fixedEqualTo(
      bool value) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.equalTo(
        property: r'fixed',
        value: value,
      ));
    });
  }

  QueryBuilder<SaleTaxLine, SaleTaxLine, QAfterFilterCondition> nameEqualTo(
    String value, {
    bool caseSensitive = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.equalTo(
        property: r'name',
        value: value,
        caseSensitive: caseSensitive,
      ));
    });
  }

  QueryBuilder<SaleTaxLine, SaleTaxLine, QAfterFilterCondition> nameGreaterThan(
    String value, {
    bool include = false,
    bool caseSensitive = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.greaterThan(
        include: include,
        property: r'name',
        value: value,
        caseSensitive: caseSensitive,
      ));
    });
  }

  QueryBuilder<SaleTaxLine, SaleTaxLine, QAfterFilterCondition> nameLessThan(
    String value, {
    bool include = false,
    bool caseSensitive = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.lessThan(
        include: include,
        property: r'name',
        value: value,
        caseSensitive: caseSensitive,
      ));
    });
  }

  QueryBuilder<SaleTaxLine, SaleTaxLine, QAfterFilterCondition> nameBetween(
    String lower,
    String upper, {
    bool includeLower = true,
    bool includeUpper = true,
    bool caseSensitive = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.between(
        property: r'name',
        lower: lower,
        includeLower: includeLower,
        upper: upper,
        includeUpper: includeUpper,
        caseSensitive: caseSensitive,
      ));
    });
  }

  QueryBuilder<SaleTaxLine, SaleTaxLine, QAfterFilterCondition> nameStartsWith(
    String value, {
    bool caseSensitive = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.startsWith(
        property: r'name',
        value: value,
        caseSensitive: caseSensitive,
      ));
    });
  }

  QueryBuilder<SaleTaxLine, SaleTaxLine, QAfterFilterCondition> nameEndsWith(
    String value, {
    bool caseSensitive = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.endsWith(
        property: r'name',
        value: value,
        caseSensitive: caseSensitive,
      ));
    });
  }

  QueryBuilder<SaleTaxLine, SaleTaxLine, QAfterFilterCondition> nameContains(
      String value,
      {bool caseSensitive = true}) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.contains(
        property: r'name',
        value: value,
        caseSensitive: caseSensitive,
      ));
    });
  }

  QueryBuilder<SaleTaxLine, SaleTaxLine, QAfterFilterCondition> nameMatches(
      String pattern,
      {bool caseSensitive = true}) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.matches(
        property: r'name',
        wildcard: pattern,
        caseSensitive: caseSensitive,
      ));
    });
  }

  QueryBuilder<SaleTaxLine, SaleTaxLine, QAfterFilterCondition> nameIsEmpty() {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.equalTo(
        property: r'name',
        value: '',
      ));
    });
  }

  QueryBuilder<SaleTaxLine, SaleTaxLine, QAfterFilterCondition>
      nameIsNotEmpty() {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.greaterThan(
        property: r'name',
        value: '',
      ));
    });
  }

  QueryBuilder<SaleTaxLine, SaleTaxLine, QAfterFilterCondition>
      rateOrAmountEqualTo(int value) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.equalTo(
        property: r'rateOrAmount',
        value: value,
      ));
    });
  }

  QueryBuilder<SaleTaxLine, SaleTaxLine, QAfterFilterCondition>
      rateOrAmountGreaterThan(
    int value, {
    bool include = false,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.greaterThan(
        include: include,
        property: r'rateOrAmount',
        value: value,
      ));
    });
  }

  QueryBuilder<SaleTaxLine, SaleTaxLine, QAfterFilterCondition>
      rateOrAmountLessThan(
    int value, {
    bool include = false,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.lessThan(
        include: include,
        property: r'rateOrAmount',
        value: value,
      ));
    });
  }

  QueryBuilder<SaleTaxLine, SaleTaxLine, QAfterFilterCondition>
      rateOrAmountBetween(
    int lower,
    int upper, {
    bool includeLower = true,
    bool includeUpper = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.between(
        property: r'rateOrAmount',
        lower: lower,
        includeLower: includeLower,
        upper: upper,
        includeUpper: includeUpper,
      ));
    });
  }

  QueryBuilder<SaleTaxLine, SaleTaxLine, QAfterFilterCondition>
      referenceIsNull() {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(const FilterCondition.isNull(
        property: r'reference',
      ));
    });
  }

  QueryBuilder<SaleTaxLine, SaleTaxLine, QAfterFilterCondition>
      referenceIsNotNull() {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(const FilterCondition.isNotNull(
        property: r'reference',
      ));
    });
  }

  QueryBuilder<SaleTaxLine, SaleTaxLine, QAfterFilterCondition>
      referenceEqualTo(
    String? value, {
    bool caseSensitive = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.equalTo(
        property: r'reference',
        value: value,
        caseSensitive: caseSensitive,
      ));
    });
  }

  QueryBuilder<SaleTaxLine, SaleTaxLine, QAfterFilterCondition>
      referenceGreaterThan(
    String? value, {
    bool include = false,
    bool caseSensitive = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.greaterThan(
        include: include,
        property: r'reference',
        value: value,
        caseSensitive: caseSensitive,
      ));
    });
  }

  QueryBuilder<SaleTaxLine, SaleTaxLine, QAfterFilterCondition>
      referenceLessThan(
    String? value, {
    bool include = false,
    bool caseSensitive = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.lessThan(
        include: include,
        property: r'reference',
        value: value,
        caseSensitive: caseSensitive,
      ));
    });
  }

  QueryBuilder<SaleTaxLine, SaleTaxLine, QAfterFilterCondition>
      referenceBetween(
    String? lower,
    String? upper, {
    bool includeLower = true,
    bool includeUpper = true,
    bool caseSensitive = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.between(
        property: r'reference',
        lower: lower,
        includeLower: includeLower,
        upper: upper,
        includeUpper: includeUpper,
        caseSensitive: caseSensitive,
      ));
    });
  }

  QueryBuilder<SaleTaxLine, SaleTaxLine, QAfterFilterCondition>
      referenceStartsWith(
    String value, {
    bool caseSensitive = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.startsWith(
        property: r'reference',
        value: value,
        caseSensitive: caseSensitive,
      ));
    });
  }

  QueryBuilder<SaleTaxLine, SaleTaxLine, QAfterFilterCondition>
      referenceEndsWith(
    String value, {
    bool caseSensitive = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.endsWith(
        property: r'reference',
        value: value,
        caseSensitive: caseSensitive,
      ));
    });
  }

  QueryBuilder<SaleTaxLine, SaleTaxLine, QAfterFilterCondition>
      referenceContains(String value, {bool caseSensitive = true}) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.contains(
        property: r'reference',
        value: value,
        caseSensitive: caseSensitive,
      ));
    });
  }

  QueryBuilder<SaleTaxLine, SaleTaxLine, QAfterFilterCondition>
      referenceMatches(String pattern, {bool caseSensitive = true}) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.matches(
        property: r'reference',
        wildcard: pattern,
        caseSensitive: caseSensitive,
      ));
    });
  }

  QueryBuilder<SaleTaxLine, SaleTaxLine, QAfterFilterCondition>
      referenceIsEmpty() {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.equalTo(
        property: r'reference',
        value: '',
      ));
    });
  }

  QueryBuilder<SaleTaxLine, SaleTaxLine, QAfterFilterCondition>
      referenceIsNotEmpty() {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.greaterThan(
        property: r'reference',
        value: '',
      ));
    });
  }

  QueryBuilder<SaleTaxLine, SaleTaxLine, QAfterFilterCondition> ruleKeyEqualTo(
    String value, {
    bool caseSensitive = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.equalTo(
        property: r'ruleKey',
        value: value,
        caseSensitive: caseSensitive,
      ));
    });
  }

  QueryBuilder<SaleTaxLine, SaleTaxLine, QAfterFilterCondition>
      ruleKeyGreaterThan(
    String value, {
    bool include = false,
    bool caseSensitive = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.greaterThan(
        include: include,
        property: r'ruleKey',
        value: value,
        caseSensitive: caseSensitive,
      ));
    });
  }

  QueryBuilder<SaleTaxLine, SaleTaxLine, QAfterFilterCondition> ruleKeyLessThan(
    String value, {
    bool include = false,
    bool caseSensitive = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.lessThan(
        include: include,
        property: r'ruleKey',
        value: value,
        caseSensitive: caseSensitive,
      ));
    });
  }

  QueryBuilder<SaleTaxLine, SaleTaxLine, QAfterFilterCondition> ruleKeyBetween(
    String lower,
    String upper, {
    bool includeLower = true,
    bool includeUpper = true,
    bool caseSensitive = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.between(
        property: r'ruleKey',
        lower: lower,
        includeLower: includeLower,
        upper: upper,
        includeUpper: includeUpper,
        caseSensitive: caseSensitive,
      ));
    });
  }

  QueryBuilder<SaleTaxLine, SaleTaxLine, QAfterFilterCondition>
      ruleKeyStartsWith(
    String value, {
    bool caseSensitive = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.startsWith(
        property: r'ruleKey',
        value: value,
        caseSensitive: caseSensitive,
      ));
    });
  }

  QueryBuilder<SaleTaxLine, SaleTaxLine, QAfterFilterCondition> ruleKeyEndsWith(
    String value, {
    bool caseSensitive = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.endsWith(
        property: r'ruleKey',
        value: value,
        caseSensitive: caseSensitive,
      ));
    });
  }

  QueryBuilder<SaleTaxLine, SaleTaxLine, QAfterFilterCondition> ruleKeyContains(
      String value,
      {bool caseSensitive = true}) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.contains(
        property: r'ruleKey',
        value: value,
        caseSensitive: caseSensitive,
      ));
    });
  }

  QueryBuilder<SaleTaxLine, SaleTaxLine, QAfterFilterCondition> ruleKeyMatches(
      String pattern,
      {bool caseSensitive = true}) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.matches(
        property: r'ruleKey',
        wildcard: pattern,
        caseSensitive: caseSensitive,
      ));
    });
  }

  QueryBuilder<SaleTaxLine, SaleTaxLine, QAfterFilterCondition>
      ruleKeyIsEmpty() {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.equalTo(
        property: r'ruleKey',
        value: '',
      ));
    });
  }

  QueryBuilder<SaleTaxLine, SaleTaxLine, QAfterFilterCondition>
      ruleKeyIsNotEmpty() {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.greaterThan(
        property: r'ruleKey',
        value: '',
      ));
    });
  }
}

extension SaleTaxLineQueryObject
    on QueryBuilder<SaleTaxLine, SaleTaxLine, QFilterCondition> {}
