-module(code_lock).
-behaviour(gen_statem).
-define(NAME, code_lock_3).

-export([start_link/2, stop/0]).
-export([button/1, set_lock_button/1, set_code/1]).
-export([init/1, callback_mode/0, terminate/3]).
-export([handle_event/4]).

start_link(Code, LockButton) ->
    gen_statem:start_link(
        {local, ?NAME}, ?MODULE, {Code, LockButton}, []
    ).
stop() ->
    gen_statem:stop(?NAME).

button(Button) ->
    gen_statem:call(?NAME, {button, Button}).
set_lock_button(LockButton) ->
    gen_statem:call(?NAME, {set_lock_button, LockButton}).
set_code(NewCode)->
    gen_statem:call(?NAME, {set_code, NewCode}).
init({Code, LockButton}) ->
    process_flag(trap_exit, true),
    Data = #{code => Code, length => length(Code), buttons => [], failed_attempts => 0},
    {ok, {locked, LockButton}, Data}.

callback_mode() ->
    [handle_event_function, state_enter].

%% State: locked
handle_event(enter, _OldState, {locked, _}, Data) ->
    do_lock(),
    {keep_state, Data#{buttons := []}};
handle_event(state_timeout, button, {locked, _}, Data) ->
    {keep_state, Data#{buttons := []}};
handle_event(
    {call, From},
    {button, Button},
    {locked, LockButton},
    #{code := Code, length := Length, buttons := Buttons, failed_attempts := Failed} = Data
) ->
    NewButtons =
        if
            length(Buttons) < Length ->
                Buttons;
            true ->
                tl(Buttons)
        end ++ [Button],
    if
        length(NewButtons) == Length ->
            if
                NewButtons =:= Code ->
                    % Correct
                    NewData = Data#{failed_attempts => 0, buttons => []},
                    {next_state, {open, LockButton}, NewData, [{reply, From, ok}]};
                % Incomplete | Incorrect
                true ->
                    New_attempts = Failed + 1,
                    NewData = Data#{failed_attempts => New_attempts, buttons => []},
                    if
                        New_attempts == 3 ->
                            {next_state, {suspended, LockButton}, NewData, [{reply, From, ok}, {state_timeout, 10000, resume}]};
                        true ->
                            {keep_state, NewData, [{reply, From, ok}, {state_timeout, 30000, button}]}
                    end
            end;
        true ->
            {keep_state, Data#{buttons := NewButtons},
                % Time in milliseconds
                [{reply, From, ok}, {state_timeout, 30_000, button}]}
    end;
%%
%% State: New code
handle_event({call, From}, {set_code, NewCode}, {StateName, _LockButton}, Data) ->
    if
        StateName == open ->
        NewData = Data#{code => NewCode, length => length(NewCode)},
        {keep_state, NewData, [{reply, From, ok}]};
        true ->
            {keep_state, Data, [{reply, From, {error, not_open}}]} 
    end;
%%
%% State: open
handle_event(enter, _OldState, {open, _}, _Data) ->
    do_unlock(),
    {keep_state_and_data,
        % Time in milliseconds
        [{state_timeout, 10_000, lock}]};
handle_event(state_timeout, lock, {open, LockButton}, Data) ->
     NewData = Data#{failed_attempts => 0, buttons  => []},
    {next_state, {locked, LockButton}, NewData};
handle_event({call, From}, {button, LockButton}, {open, LockButton}, Data) ->
    NewData = Data#{failed_attempts => 0, buttons  => []},   
    {next_state, {locked, LockButton}, NewData, [{reply, From, ok}]};
handle_event({call, From}, {button, _}, {open, _}, Data) ->
    {keep_state_and_data, Data, [{reply, From, {error, already_open}}]};
%%
%% State: sus
handle_event(enter, _OldState, {suspended, _LockButton}, Data) ->
    do_sus(),
    {keep_state, Data};
handle_event({call, From}, {button, _Button}, {suspended, _LockButton}, Data) ->
    {keep_state, Data, [{reply, From, {error, suspended}}]};
handle_event(state_timeout, resume, {suspended, LockButton}, Data) ->
    NewData = Data#{failed_attempts => 0, buttons => []},
    {next_state, {locked, LockButton}, NewData};

%%
%% Common events
handle_event(
    {call, From},
    {set_lock_button, NewLockButton},
    {StateName, OldLockButton},
    Data
) ->
    {next_state, {StateName, NewLockButton}, Data, [{reply, From, OldLockButton}]}.
do_lock() ->
    io:format("Locked~n", []).
do_unlock() ->
    io:format("Open~n", []).
do_sus() ->
    io:format("Suspended~n", []).

terminate(_Reason, State, _Data) ->
    case State of
        {locked, _} -> ok;
        _ -> do_lock()    
    end,
    ok.
