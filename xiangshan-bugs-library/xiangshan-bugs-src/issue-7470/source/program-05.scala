  when(io.randomio.random_req && io.randomio.random_val) {
    random_vec_data := Cat(random_vec_data(127,1), io.randomio.random_data)
  }
