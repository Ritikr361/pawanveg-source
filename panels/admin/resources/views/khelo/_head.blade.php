{{-- Khelo pages ka upar wala hissa + tab patti. $title chahiye. --}}
<div class="row page-titles">
    <div class="col-md-5 align-self-center">
        <h3 class="text-themecolor">{{ $title }}</h3>
    </div>
    <div class="col-md-7 align-self-center">
        <ol class="breadcrumb">
            <li class="breadcrumb-item"><a href="{{ url('/dashboard') }}">{{ trans('lang.dashboard') }}</a></li>
            <li class="breadcrumb-item"><a href="{{ url('/khelo') }}">Khelo &amp; Creator</a></li>
            <li class="breadcrumb-item active">{{ $title }}</li>
        </ol>
    </div>
</div>
<div class="container-fluid pb-0">
    <ul class="nav nav-tabs mb-3">
        @foreach ([['khelo', 'Dashboard'], ['khelo/reels', 'Creator Reels'], ['khelo/coins', 'Coins'], ['khelo/inaam', 'Rewards'], ['khelo/settings', 'Settings']] as $t)
            <li class="nav-item">
                <a class="nav-link {{ request()->is($t[0]) ? 'active' : '' }}" href="{{ url($t[0]) }}">{{ $t[1] }}</a>
            </li>
        @endforeach
    </ul>
</div>
