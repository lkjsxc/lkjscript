# replaces: compiler_ir/ir_binary.lkj
# expect: reject E_UNIT_LAW
# reason: reader cursor differs from the client method model
/self.at += 8; Some(value)/s/+= 8/+= 7/
