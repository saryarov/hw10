-module(code_lock_tests).
-include_lib("eunit/include/eunit.hrl").

open_test() ->
    {ok, Pid} = code_lock:start_link([1,2,3,3], 0),
    code_lock:button(1),
    code_lock:button(2),
    code_lock:button(3),
    code_lock:button(3),
    {Data, _} = sys:get_state(Pid),
    ?assertEqual({open, 0}, Data),
    code_lock:stop().

sus_test() ->
    {ok, Pid} = code_lock:start_link([1,2], 0),
    code_lock:button(1),
    code_lock:button(1),
    code_lock:button(1),
    code_lock:button(1),
    code_lock:button(1),
    code_lock:button(1),
    {Data, _} = sys:get_state(Pid),
    ?assertEqual({suspended, 0}, Data),
    code_lock:stop().

close_test() ->
    {ok, Pid} = code_lock:start_link([1,2], 0),
    {Data, _} = sys:get_state(Pid),
    ?assertEqual({locked, 0}, Data),
    code_lock:stop().

setPassword_test() ->
    {ok, Pid} = code_lock:start_link([1,2], 0),
    code_lock:button(1),
    code_lock:button(2),
    code_lock:set_code([1,2,3]),
    code_lock:button(0),
    code_lock:button(1),
    code_lock:button(2),
    code_lock:button(3),
    {Data, _} = sys:get_state(Pid),
    ?assertEqual({open, 0}, Data),
    code_lock:stop().
