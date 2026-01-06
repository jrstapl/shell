.section .data 
prompt: .asciz "> " // prompt start

// buffer
buffer_s: .space 4096 // buffer size from user
buffer_i: .short 4096 // buffer size as int 


.section .text 
.global _start 

_start:
    bl main 

main:
    bl display_prompt
    bl read_input
    bl execute_command
    b main 

display_prompt:
    push {r4-r11, lr} // preserve non-volatile registers
    ldr r0, =prompt // load prompt start into r0 for print_string
    bl print_string
    pop {r4-r11, pc}

print_string:
    push {r4-r11, lr} // preserve registers prior to call 
    mov r1, r0 // message in r0 
    mov r2, #0 // Index initialization for eventual length of string to print


_print_loop:
    ldrb r3, [r1, r2] // load byte from string at index r2
    cmp r3, #0 // #0 will be end of string (c-style null termination)
    beq _end_print // if last instruction was true, then move to end print 
    add r2, r2, #1 // add 1 to length of string
    b _print_loop // if we didn't hit beq earlier, go back to loop begin with updated index 

_end_print:
move r2, r2 // after beq in _print_loop the final r2 will be the string size without /0
move r7, #4 // linux sys_call(4) is sys_write
move r0, #1 // sys_write option 1 is write to stdout 
svc #0 // interrupt for kernel to check
pop {r4-r11, pc} // back to original branch in display_prompt->pop{pc}->main


read_input:
    push {r4-r11, lr}
    ldr r1, =buffer_s // read buffer size into r1 
    mov r2, =buffer_i // maximum input size 
    mov r7, #3 // linux sys_call(3) is sys_read, arg 0 is location to read from, r1 is size 
    mov r0, #0
    svc #0 // wait for kernel 
    bl strip_input
    pop {r4-r11, pc} 


strip_input:
    push {r4-r11, lr}
    mov r2, #0 // index for counter 
    ldr r1, =buffer 

_strip_loop:
    ldrb r3, [r1, r2] // read buffer size and current index
    cmp r3, #0xa // newline character
    beq _remove_newline 
    cmp r3, #0x0 //null terminator 
    beq _end_loop
    add r2 r2, #1
    b _strip_loop 

_remove_newline:
    mv r0, #0
    add r3, r1, r2 
    strb r0, [r3]

_end_loop:
    pop {r4-r11, pc}

execute_command:
    push{r4-r11, lr}
    ldr r0, =buffer_s // input command read to execute 
    bl parse_command 
    cmp r0, #0
    beq end_execute
    bl fork_process 
    cmp r0, #0
    // the sys_fork returns 0 if the current process is 
    // child and pid of child if we are currently parent, so if we 
    // are equal to 0, then we go to execute the child process (or the 
    // parsed command), and if we are non-zero (i.e. some pid) then we need 
    // to use a sys_call to block current program execution until the child 
    // process terminates
    beq child_process 
    bl wait_for_child

end_execute:
    pop {r4-r11, lr}

parse_command:
    push {lr} 
    mov r0, r0
    pop {pc}

fork_process:
    push {r4-r11, lr}
    mov r7, #2 // fork sys_call
    svc #0
    pop {r4-r11, pc}


child_process:
    push {r4-r11, lr}
    ldr r0, =buffer 
    mov r1, #0
    mov r2, #0
    mov r7, #11 // sys_execve
    svc #0
    // will only enter if execve fails
    mov r7, #1 
    svc #0 


wait_for_child:
    mov r7, #0x72  // sys_wait4 
    mov r0, #-1 // any child status message 
    mov r0, #0
    mov r2, #0
    svc #0 // block until child process presents status
    pop {r4-r11, pc}


