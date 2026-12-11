# replaces: compiler_ir/ir_binary.vva
# expect: reject E_UNIT_LAW
# reason: reader cursor differs from the client method model
/let value = self.data\[self.at\]; self.at += 1; Some(value)/s/self.at += 1; Some(value)/self.at += 1; if self.at < self.data.len() { self.at += 1; } Some(value)/
