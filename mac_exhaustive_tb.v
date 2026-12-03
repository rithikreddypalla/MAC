`timescale 1ns/1ps

// Exhaustive test of the MAC unit.
//
// Streams every one of the 65536 signed 8-bit operand pairs through the MAC on
// consecutive clock cycles and, on every cycle, compares the accumulator
// output with a software running sum. This checks the multiplier for all
// inputs and the pipeline at full throughput.
module mac_exhaustive_tb;

    localparam LATENCY = 3;   // register stages between input and accumulator

    reg         clk = 0;
    reg         rst = 1;
    reg  [7:0]  a = 0, b = 0;
    wire [31:0] result;

    mac dut (.clk(clk), .rst(rst), .a(a), .b(b), .result(result));

    always #5 clk = ~clk;

    integer ia, ib, n, acc, errors, checked, i;
    integer hist [0:LATENCY];   // running sum after each of the last inputs

    task check;
        begin
            if (n >= LATENCY) begin
                checked = checked + 1;
                if ($signed(result) !== hist[(n - LATENCY) % (LATENCY + 1)]) begin
                    errors = errors + 1;
                    if (errors <= 10)
                        $display("MISMATCH at input %0d got %0d expected %0d",
                                 n - LATENCY, $signed(result),
                                 hist[(n - LATENCY) % (LATENCY + 1)]);
                end
            end
        end
    endtask

    task apply;
        input integer xa, xb;
        begin
            @(negedge clk);
            check;
            a = xa[7:0];
            b = xb[7:0];
            acc = acc + xa * xb;
            hist[n % (LATENCY + 1)] = acc;
            n = n + 1;
        end
    endtask

    initial begin
        errors = 0; checked = 0; acc = 0; n = 0;
        for (i = 0; i <= LATENCY; i = i + 1) hist[i] = 0;

        repeat (3) @(posedge clk);
        @(negedge clk) rst = 0;

        for (ia = -128; ia <= 127; ia = ia + 1)
            for (ib = -128; ib <= 127; ib = ib + 1)
                apply(ia, ib);

        // Flush the pipeline with zero inputs
        repeat (LATENCY + 1) apply(0, 0);

        if (errors == 0)
            $display("ALL TESTS PASSED (%0d operand pairs, %0d cycles checked)", 65536, checked);
        else
            $display("FAILED with %0d mismatches", errors);
        $finish;
    end

endmodule
