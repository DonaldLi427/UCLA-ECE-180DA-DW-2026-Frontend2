package fe_pkg;

    import rv32_ooo_pkg::*;

    typedef struct packed {
        logic [XLEN-1:0] pc;
        logic [31:0]     inst0;
        logic [31:0]     inst1;
        logic [1:0]      error;
        logic            lane1_valid;
        logic [XLEN-1:0] pred_next0;
        logic [XLEN-1:0] pred_next1;
    } fetch_packet_t;

    typedef struct packed {
        decoded_uop_t lane0;
        decoded_uop_t lane1;
        logic         lane1_valid;
    } decode_packet_t;

endpackage
