// GENERATED CODE - DO NOT MODIFY BY HAND
// coverage:ignore-file
// ignore_for_file: type=lint, type=warning, deprecated_member_use, deprecated_member_use_from_same_package
// ignore_for_file: unused_element, deprecated_member_use, deprecated_member_use_from_same_package, use_function_type_syntax_for_parameters, unnecessary_const, avoid_init_to_null, invalid_override_different_default_values_named, prefer_expression_function_bodies, annotate_overrides, invalid_annotation_target, unnecessary_question_mark

part of 'ytm_search_state.dart';

// **************************************************************************
// FreezedGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// dart format off
T _$identity<T>(T value) => value;

/// @nodoc
mixin _$YtmSearchState {
  String get query;
  List<YtmTrack> get results;
  bool get isLoading;
  bool get isLoadingMore;
  bool get hasSearched;
  bool get loadMoreFailed;
  AppError? get error;

  /// Create a copy of YtmSearchState
  /// with the given fields replaced by the non-null parameter values.
  @JsonKey(includeFromJson: false, includeToJson: false)
  @pragma('vm:prefer-inline')
  $YtmSearchStateCopyWith<YtmSearchState> get copyWith =>
      _$YtmSearchStateCopyWithImpl<YtmSearchState>(
          this as YtmSearchState, _$identity);

  @override
  bool operator ==(Object other) {
    final _this = this as YtmSearchState;
    return identical(this, other) ||
        (other.runtimeType == runtimeType &&
            other is YtmSearchState &&
            (identical(other.query, _this.query) ||
                other.query == _this.query) &&
            const DeepCollectionEquality()
                .equals(other.results, _this.results) &&
            (identical(other.isLoading, _this.isLoading) ||
                other.isLoading == _this.isLoading) &&
            (identical(other.isLoadingMore, _this.isLoadingMore) ||
                other.isLoadingMore == _this.isLoadingMore) &&
            (identical(other.hasSearched, _this.hasSearched) ||
                other.hasSearched == _this.hasSearched) &&
            (identical(other.loadMoreFailed, _this.loadMoreFailed) ||
                other.loadMoreFailed == _this.loadMoreFailed) &&
            (identical(other.error, _this.error) ||
                other.error == _this.error));
  }

  @override
  int get hashCode {
    final _this = this as YtmSearchState;
    return Object.hash(
        runtimeType,
        _this.query,
        const DeepCollectionEquality().hash(_this.results),
        _this.isLoading,
        _this.isLoadingMore,
        _this.hasSearched,
        _this.loadMoreFailed,
        _this.error);
  }

  @override
  String toString() {
    final _this = this as YtmSearchState;
    return 'YtmSearchState(query: ${_this.query}, results: ${_this.results}, isLoading: ${_this.isLoading}, isLoadingMore: ${_this.isLoadingMore}, hasSearched: ${_this.hasSearched}, loadMoreFailed: ${_this.loadMoreFailed}, error: ${_this.error})';
  }
}

/// @nodoc
abstract mixin class $YtmSearchStateCopyWith<$Res> {
  factory $YtmSearchStateCopyWith(
          YtmSearchState value, $Res Function(YtmSearchState) _then) =
      _$YtmSearchStateCopyWithImpl;
  @useResult
  $Res call(
      {String query,
      List<YtmTrack> results,
      bool isLoading,
      bool isLoadingMore,
      bool hasSearched,
      bool loadMoreFailed,
      AppError? error});
}

/// @nodoc
class _$YtmSearchStateCopyWithImpl<$Res>
    implements $YtmSearchStateCopyWith<$Res> {
  _$YtmSearchStateCopyWithImpl(this._self, this._then);

  final YtmSearchState _self;
  final $Res Function(YtmSearchState) _then;

  /// Create a copy of YtmSearchState
  /// with the given fields replaced by the non-null parameter values.
  @pragma('vm:prefer-inline')
  @override
  $Res call({
    Object? query = null,
    Object? results = null,
    Object? isLoading = null,
    Object? isLoadingMore = null,
    Object? hasSearched = null,
    Object? loadMoreFailed = null,
    Object? error = freezed,
  }) {
    return _then(YtmSearchState(
      query: null == query
          ? _self.query
          : query // ignore: cast_nullable_to_non_nullable
              as String,
      results: null == results
          ? _self.results
          : results // ignore: cast_nullable_to_non_nullable
              as List<YtmTrack>,
      isLoading: null == isLoading
          ? _self.isLoading
          : isLoading // ignore: cast_nullable_to_non_nullable
              as bool,
      isLoadingMore: null == isLoadingMore
          ? _self.isLoadingMore
          : isLoadingMore // ignore: cast_nullable_to_non_nullable
              as bool,
      hasSearched: null == hasSearched
          ? _self.hasSearched
          : hasSearched // ignore: cast_nullable_to_non_nullable
              as bool,
      loadMoreFailed: null == loadMoreFailed
          ? _self.loadMoreFailed
          : loadMoreFailed // ignore: cast_nullable_to_non_nullable
              as bool,
      error: freezed == error
          ? _self.error
          : error // ignore: cast_nullable_to_non_nullable
              as AppError?,
    ));
  }
}

/// Adds pattern-matching-related methods to [YtmSearchState].
extension YtmSearchStatePatterns on YtmSearchState {
  /// A variant of `map` that fallback to returning `orElse`.
  ///
  /// It is equivalent to doing:
  /// ```dart
  /// switch (sealedClass) {
  ///   case final Subclass value:
  ///     return ...;
  ///   case _:
  ///     return orElse();
  /// }
  /// ```

  @optionalTypeArgs
  TResult maybeMap<TResult extends Object?>(
    TResult Function(_YtmSearchState value)? $default, {
    required TResult orElse(),
  }) {
    final _that = this;
    switch (_that) {
      case _YtmSearchState() when $default != null:
        return $default(_that);
      case _:
        return orElse();
    }
  }

  /// A `switch`-like method, using callbacks.
  ///
  /// Callbacks receives the raw object, upcasted.
  /// It is equivalent to doing:
  /// ```dart
  /// switch (sealedClass) {
  ///   case final Subclass value:
  ///     return ...;
  ///   case final Subclass2 value:
  ///     return ...;
  /// }
  /// ```

  @optionalTypeArgs
  TResult map<TResult extends Object?>(
    TResult Function(_YtmSearchState value) $default,
  ) {
    final _that = this;
    switch (_that) {
      case _YtmSearchState():
        return $default(_that);
      case _:
        throw StateError('Unexpected subclass');
    }
  }

  /// A variant of `map` that fallback to returning `null`.
  ///
  /// It is equivalent to doing:
  /// ```dart
  /// switch (sealedClass) {
  ///   case final Subclass value:
  ///     return ...;
  ///   case _:
  ///     return null;
  /// }
  /// ```

  @optionalTypeArgs
  TResult? mapOrNull<TResult extends Object?>(
    TResult? Function(_YtmSearchState value)? $default,
  ) {
    final _that = this;
    switch (_that) {
      case _YtmSearchState() when $default != null:
        return $default(_that);
      case _:
        return null;
    }
  }

  /// A variant of `when` that fallback to an `orElse` callback.
  ///
  /// It is equivalent to doing:
  /// ```dart
  /// switch (sealedClass) {
  ///   case Subclass(:final field):
  ///     return ...;
  ///   case _:
  ///     return orElse();
  /// }
  /// ```

  @optionalTypeArgs
  TResult maybeWhen<TResult extends Object?>(
    TResult Function(
            String query,
            List<YtmTrack> results,
            bool isLoading,
            bool isLoadingMore,
            bool hasSearched,
            bool loadMoreFailed,
            AppError? error)?
        $default, {
    required TResult orElse(),
  }) {
    final _that = this;
    switch (_that) {
      case _YtmSearchState() when $default != null:
        return $default(
            _that.query,
            _that.results,
            _that.isLoading,
            _that.isLoadingMore,
            _that.hasSearched,
            _that.loadMoreFailed,
            _that.error);
      case _:
        return orElse();
    }
  }

  /// A `switch`-like method, using callbacks.
  ///
  /// As opposed to `map`, this offers destructuring.
  /// It is equivalent to doing:
  /// ```dart
  /// switch (sealedClass) {
  ///   case Subclass(:final field):
  ///     return ...;
  ///   case Subclass2(:final field2):
  ///     return ...;
  /// }
  /// ```

  @optionalTypeArgs
  TResult when<TResult extends Object?>(
    TResult Function(
            String query,
            List<YtmTrack> results,
            bool isLoading,
            bool isLoadingMore,
            bool hasSearched,
            bool loadMoreFailed,
            AppError? error)
        $default,
  ) {
    final _that = this;
    switch (_that) {
      case _YtmSearchState():
        return $default(
            _that.query,
            _that.results,
            _that.isLoading,
            _that.isLoadingMore,
            _that.hasSearched,
            _that.loadMoreFailed,
            _that.error);
      case _:
        throw StateError('Unexpected subclass');
    }
  }

  /// A variant of `when` that fallback to returning `null`
  ///
  /// It is equivalent to doing:
  /// ```dart
  /// switch (sealedClass) {
  ///   case Subclass(:final field):
  ///     return ...;
  ///   case _:
  ///     return null;
  /// }
  /// ```

  @optionalTypeArgs
  TResult? whenOrNull<TResult extends Object?>(
    TResult? Function(
            String query,
            List<YtmTrack> results,
            bool isLoading,
            bool isLoadingMore,
            bool hasSearched,
            bool loadMoreFailed,
            AppError? error)?
        $default,
  ) {
    final _that = this;
    switch (_that) {
      case _YtmSearchState() when $default != null:
        return $default(
            _that.query,
            _that.results,
            _that.isLoading,
            _that.isLoadingMore,
            _that.hasSearched,
            _that.loadMoreFailed,
            _that.error);
      case _:
        return null;
    }
  }
}

/// @nodoc

class _YtmSearchState extends YtmSearchState {
  const _YtmSearchState(
      {this.query = '',
      List<YtmTrack> results = const [],
      this.isLoading = false,
      this.isLoadingMore = false,
      this.hasSearched = false,
      this.loadMoreFailed = false,
      this.error})
      : _results = results,
        super._();

  @override
  @JsonKey()
  final String query;
  final List<YtmTrack> _results;
  @override
  @JsonKey()
  List<YtmTrack> get results {
    if (_results is EqualUnmodifiableListView) return _results;
    // ignore: implicit_dynamic_type
    return EqualUnmodifiableListView(_results);
  }

  @override
  @JsonKey()
  final bool isLoading;
  @override
  @JsonKey()
  final bool isLoadingMore;
  @override
  @JsonKey()
  final bool hasSearched;
  @override
  @JsonKey()
  final bool loadMoreFailed;
  @override
  final AppError? error;

  /// Create a copy of YtmSearchState
  /// with the given fields replaced by the non-null parameter values.
  @override
  @JsonKey(includeFromJson: false, includeToJson: false)
  @pragma('vm:prefer-inline')
  _$YtmSearchStateCopyWith<_YtmSearchState> get copyWith =>
      __$YtmSearchStateCopyWithImpl<_YtmSearchState>(this, _$identity);

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other.runtimeType == runtimeType &&
            other is _YtmSearchState &&
            (identical(other.query, query) || other.query == query) &&
            const DeepCollectionEquality().equals(other.results, _results) &&
            (identical(other.isLoading, isLoading) ||
                other.isLoading == isLoading) &&
            (identical(other.isLoadingMore, isLoadingMore) ||
                other.isLoadingMore == isLoadingMore) &&
            (identical(other.hasSearched, hasSearched) ||
                other.hasSearched == hasSearched) &&
            (identical(other.loadMoreFailed, loadMoreFailed) ||
                other.loadMoreFailed == loadMoreFailed) &&
            (identical(other.error, error) || other.error == error));
  }

  @override
  int get hashCode {
    return Object.hash(
        runtimeType,
        query,
        const DeepCollectionEquality().hash(_results),
        isLoading,
        isLoadingMore,
        hasSearched,
        loadMoreFailed,
        error);
  }

  @override
  String toString() {
    return 'YtmSearchState(query: $query, results: $results, isLoading: $isLoading, isLoadingMore: $isLoadingMore, hasSearched: $hasSearched, loadMoreFailed: $loadMoreFailed, error: $error)';
  }
}

/// @nodoc
abstract mixin class _$YtmSearchStateCopyWith<$Res>
    implements $YtmSearchStateCopyWith<$Res> {
  factory _$YtmSearchStateCopyWith(
          _YtmSearchState value, $Res Function(_YtmSearchState) _then) =
      __$YtmSearchStateCopyWithImpl;
  @override
  @useResult
  $Res call(
      {String query,
      List<YtmTrack> results,
      bool isLoading,
      bool isLoadingMore,
      bool hasSearched,
      bool loadMoreFailed,
      AppError? error});
}

/// @nodoc
class __$YtmSearchStateCopyWithImpl<$Res>
    implements _$YtmSearchStateCopyWith<$Res> {
  __$YtmSearchStateCopyWithImpl(this._self, this._then);

  final _YtmSearchState _self;
  final $Res Function(_YtmSearchState) _then;

  /// Create a copy of YtmSearchState
  /// with the given fields replaced by the non-null parameter values.
  @override
  @pragma('vm:prefer-inline')
  $Res call({
    Object? query = null,
    Object? results = null,
    Object? isLoading = null,
    Object? isLoadingMore = null,
    Object? hasSearched = null,
    Object? loadMoreFailed = null,
    Object? error = freezed,
  }) {
    return _then(_YtmSearchState(
      query: null == query
          ? _self.query
          : query // ignore: cast_nullable_to_non_nullable
              as String,
      results: null == results
          ? _self._results
          : results // ignore: cast_nullable_to_non_nullable
              as List<YtmTrack>,
      isLoading: null == isLoading
          ? _self.isLoading
          : isLoading // ignore: cast_nullable_to_non_nullable
              as bool,
      isLoadingMore: null == isLoadingMore
          ? _self.isLoadingMore
          : isLoadingMore // ignore: cast_nullable_to_non_nullable
              as bool,
      hasSearched: null == hasSearched
          ? _self.hasSearched
          : hasSearched // ignore: cast_nullable_to_non_nullable
              as bool,
      loadMoreFailed: null == loadMoreFailed
          ? _self.loadMoreFailed
          : loadMoreFailed // ignore: cast_nullable_to_non_nullable
              as bool,
      error: freezed == error
          ? _self.error
          : error // ignore: cast_nullable_to_non_nullable
              as AppError?,
    ));
  }
}

// dart format on
